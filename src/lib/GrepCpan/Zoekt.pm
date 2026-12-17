package GrepCpan::Zoekt;

use v5.036;
use GrepCpan::std;

use HTTP::Tiny       ();
use Cpanel::JSON::XS ();
use Encode           ();

=pod

Lists the files matching a search from a zoekt trigram index (zoekt-webserver)
instead of reading every file with git grep. It answers only with the list git
grep would give; otherwise it returns undef and the caller runs git grep.

=cut

use Simple::Accessor qw{ url root http json retry_at };

# A search stops after 3 s. /api/list gets 2 s, /api/search 5 s, and after a
# failure git grep answers alone for 60 s, so a hung server costs little.
use constant MAX_WALL_TIME_NS => 3_000_000_000;
use constant LIST_TIMEOUT     => 2;
use constant SEARCH_TIMEOUT   => 5;
use constant RETRY_AFTER      => 60;

# zoekt indexes a skipped file (binary, tiny, too large) as one of these texts
use constant NOT_INDEXED => map {"NOT-INDEXED: $_"} (
    'exceeds the maximum size limit',
    'contains too few trigrams',
    'contains binary content',
    'contains too many trigrams',
    'unknown skip reason',
);

sub _build_http($self) {
    return HTTP::Tiny->new( timeout => SEARCH_TIMEOUT );
}

sub _build_json($self) {
    return Cpanel::JSON::XS->new->utf8->canonical;
}

sub _build_retry_at($self) { return 0 }

sub _build_root($self) {
    die 'root, the work tree git grep reads, is required';
}

# The zoekt query for git grep -l of $search (UTF-8 bytes) in $pathspecs, or undef
# when zoekt cannot give the same list: PCRE, under 3 characters, case insensitive
# with non-ASCII, 'k' or 's' (zoekt also folds them to U+212A and U+017F; git folds
# ASCII only), or text of a NOT_INDEXED placeholder.
sub query ( $search, $flavor, $caseinsensitive, $pathspecs ) {

    return undef unless $flavor eq q{--fixed-string};

    my $chars = Encode::decode( 'UTF-8', $search );
    return undef if length($chars) < 3;
    return undef if $caseinsensitive && $chars =~ m{[^\x00-\x7f]|[kKsS]};
    my $needle = $caseinsensitive ? lc $chars : $chars;
    return undef
        if grep { index( $caseinsensitive ? lc : $_, $needle ) >= 0 }
        NOT_INDEXED;

    my ( @include, @exclude );
    foreach my $spec (@$pathspecs) {
        my ( $is_exclude, $regex ) = pathspec_regex($spec);
        push @{ $is_exclude ? \@exclude : \@include }, $regex;
    }
    return undef unless @include;

    my $content = ( $caseinsensitive ? '(?i)' : '' ) . _regex_literal($chars);

    # case:yes keeps the file: filters case-sensitive, as git pathspecs are
    my @query = ( 'type:file', 'case:yes' );
    push @query,
        '(' . join( ' or ', map { 'file:' . _quote($_) } @include ) . ')';
    push @query, map { '-file:' . _quote($_) } @exclude;
    push @query, 'content:' . _quote($content);

    return join ' ', @query;
}

# A git pathspec, as _get_match_cache builds it, as an RE2 regex over the path.
# Without :(glob) magic, '*' and '?' also match '/'; a pathspec with no wildcard
# matches that path or a directory prefix; ':!' excludes and ':!/' starts at the top.
sub pathspec_regex($spec) {

    my $is_exclude = $spec =~ s{^:!}{} ? 1 : 0;
    $spec =~ s{^/}{} if $is_exclude;

    if ( $spec !~ m{[*?\[]} ) {
        $spec =~ s{/$}{};
        return ( $is_exclude, '^' . _regex_literal($spec) . '(?:/|$)' );
    }

    my $regex = '^';
    while ( length $spec ) {
        if    ( $spec =~ s{^\*}{} )           { $regex .= '.*' }
        elsif ( $spec =~ s{^\?}{} )           { $regex .= '.' }
        elsif ( $spec =~ s{^(\[[^\]]+\])}{} ) { $regex .= $1 }
        else {
            $spec =~ s{^(.)}{}s;
            $regex .= _regex_literal($1);
        }
    }

    return ( $is_exclude, $regex . '$' );
}

# escape the RE2 metacharacters, so the regex matches the text literally
sub _regex_literal($s) {
    $s =~ s{([\\.+*?()|\[\]{}^\$])}{\\$1}g;
    return $s;
}

# a quoted zoekt query value: a backslash and a double quote get a backslash
sub _quote($s) {
    $s =~ s{([\\"])}{\\$1}g;
    return qq{"$s"};
}

# The matching files, up to $limit + 1 so the caller can tell a longer list,
# or undef when zoekt cannot give the list git grep would: the caller then runs
# git grep. $head is the full commit id git grep reads.
sub list_files ( $self, $query, $head, $limit ) {

    return undef if time < $self->retry_at;

    my $indexed = $self->_post( '/api/list', { Q => '' }, LIST_TIMEOUT )
        // return undef;
    my @versions = map { $_->{Version} // '' }
        map { @{ $_->{Repository}->{Branches} // [] } }
        @{ $indexed->{List}->{Repos} // [] };
    return $self->_fail("zoekt index is not at HEAD $head (has: @versions)")
        unless @versions == 1 && $versions[0] eq $head;

    my $found = $self->_post(
        '/api/search',
        {
            Q    => $query,
            Opts => {
                ShardMaxMatchCount => $limit + 1,
                TotalMaxMatchCount => $limit + 1,
                MaxWallTime        => MAX_WALL_TIME_NS,
            },
        },
        SEARCH_TIMEOUT
    ) // return undef;

    my $result = $found->{Result};
    return $self->_fail('zoekt /api/search sent no Result')
        unless ref $result eq 'HASH';
    my $found_files = $result->{Files} // [];
    return $self->_fail('zoekt /api/search sent no Files list')
        unless ref $found_files eq 'ARRAY';

    # an index swapped between the two calls answers from another commit
    if ( grep { ( $_->{Version} // '' ) ne $head } @$found_files ) {
        warn "zoekt index changed during the search, using git grep";
        return undef;
    }

    # git grep skips a symlink; zoekt indexes the path it points to as text
    my @files = grep { !-l $self->root . "/$_" }
        map { $_->{FileName} // '' } @$found_files;

    # a limit or the timer skipped files: only a list over $limit is usable
    my $cut_short
        = $result->{FilesSkipped}
        || $result->{ShardsSkipped}
        || $result->{Crashes};
    if ( $cut_short && @files <= $limit ) {
        warn "zoekt search was cut short, using git grep";
        return undef;
    }

    # git quotes a path with a control, '"', '\' or non-ASCII character, and
    # zoekt turns invalid UTF-8 into U+FFFD
    return undef if grep {m{[^\x20-\x7e]|["\\]}} @files;

    return [ sort @files ];
}

# warns, and lets git grep answer alone for RETRY_AFTER seconds
sub _fail ( $self, $message ) {
    warn "$message, using git grep";
    $self->retry_at( time + RETRY_AFTER );
    return undef;
}

sub _post ( $self, $path, $body, $timeout ) {

    $self->http->timeout($timeout);
    my $response = $self->http->post( $self->url . $path,
        { content => $self->json->encode($body) } );

    return $self->_fail(
        "zoekt $path failed: $response->{status} $response->{reason}")
        unless $response->{success};

    my $data = eval { $self->json->decode( $response->{content} ) };
    return $self->_fail("zoekt $path sent no JSON object")
        unless ref $data eq 'HASH';

    return $data;
}

1;
