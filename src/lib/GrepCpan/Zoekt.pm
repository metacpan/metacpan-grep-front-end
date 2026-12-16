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

use Simple::Accessor qw{ url http json };

# zoekt-webserver stops a search after 5 s; the HTTP call gives up after 10 s
use constant MAX_WALL_TIME_NS => 5_000_000_000;
use constant HTTP_TIMEOUT     => 10;

sub _build_http($self) {
    return HTTP::Tiny->new( timeout => HTTP_TIMEOUT );
}

sub _build_json($self) {
    return Cpanel::JSON::XS->new->utf8->canonical;
}

# The zoekt query for git grep -l of $search (UTF-8 bytes) in $pathspecs, or undef
# when zoekt cannot give the same list: a PCRE search, fewer than 3 characters (no
# trigram), or a case insensitive non-ASCII one (git folds ASCII letters only).
sub query ( $search, $flavor, $caseinsensitive, $pathspecs ) {

    return undef unless $flavor eq q{--fixed-string};

    my $chars = Encode::decode( 'UTF-8', $search );
    return undef if length($chars) < 3;
    return undef if $caseinsensitive && $chars =~ m{[^\x00-\x7f]};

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
# or undef when the server cannot answer or its index is not at $head (a
# commit id or a prefix of one): the caller then runs git grep.
sub list_files ( $self, $query, $head, $limit ) {

    my $indexed  = $self->_post( '/api/list', { Q => '' } ) // return undef;
    my @repos    = @{ $indexed->{List}->{Repos} // [] };
    my @versions = map { $_->{Version} // '' }
        map { @{ $_->{Repository}->{Branches} // [] } } @repos;
    unless ( @versions == 1 && index( $versions[0], $head ) == 0 ) {
        warn
            "zoekt index is not at HEAD $head (has: @versions), using git grep";
        return undef;
    }

    my $found = $self->_post(
        '/api/search',
        {
            Q    => $query,
            Opts => {
                ShardMaxMatchCount => $limit + 1,
                TotalMaxMatchCount => $limit + 1,
                MaxWallTime        => MAX_WALL_TIME_NS,
            },
        }
    ) // return undef;

    # a search stopped by its time limit or a crashed shard has a partial list
    my $result = $found->{Result} // {};
    if (   ( $result->{Duration} // 0 ) >= MAX_WALL_TIME_NS
        || ( $result->{Crashes} // 0 ) )
    {
        warn "zoekt search was cut short, using git grep";
        return undef;
    }

    # the rest of the search works on UTF-8 bytes, as git prints them
    return [ sort map { Encode::encode( 'UTF-8', $_->{FileName} ) }
            @{ $result->{Files} // [] } ];
}

sub _post ( $self, $path, $body ) {

    my $response = $self->http->post( $self->url . $path,
        { content => $self->json->encode($body) } );

    unless ( $response->{success} ) {
        warn "zoekt $path failed: $response->{status} $response->{reason}";
        return undef;
    }

    my $data = eval { $self->json->decode( $response->{content} ) };
    warn "zoekt $path sent no JSON: $@" unless $data;

    return $data;
}

1;
