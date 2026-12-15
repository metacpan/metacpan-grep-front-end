use v5.36;

use strict;
use warnings;

use Test2::V0;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

use File::Temp ();
use File::Path ();

# do_search runs the pattern the user typed, unchanged (issue #41)

my $git = ( grep { -x $_ } qw{ /opt/homebrew/bin/git /usr/bin/git } )[0]
    or skip_all 'missing git binary';

$grepcpan::VERSION = q[0.01];

my $tmp
    = File::Temp->newdir( "grep-regex-XXXXXX", DIR => '/tmp', UNLINK => 1 );
my $repo = $tmp->dirname . '/repo';

my %files = (
    'distros/L/Language-Expr/t/parse.t' =>
        qq[{text=>'map({1<}, [])', parse_error=>qr/invalid syntax/i},\n],
    'distros/Q/Quant-Ok/lib/Quant/Ok.pm' =>
        qq[my \$re = qr/a(\{12,345\})/;\n],
    'distros/O/Off-Tight/lib/Off/Tight.pm'       => qq[Off(1);\n],
    'distros/O/Off-Spaced/lib/Off/Spaced.pm'     => qq[Off  (1);\n],
    'distros/U/Unicode-Text/lib/Unicode/Text.pm' =>
        qq[my \$s = '\x{1F600} \x{65E5}\x{672C} caf\x{E9}';\n],
    'distros/N/Nul-Split/lib/Nul/Split.pm' => qq[my \$pre;\n],
);

foreach my $path ( sort keys %files ) {
    my $full = "$repo/$path";
    File::Path::make_path( $full =~ s{/[^/]+$}{}r );
    open( my $fh, '>:encoding(UTF-8)', $full )
        or die "Cannot write $full: $!";
    print {$fh} $files{$path};
    close $fh;
}

foreach my $cmd (
    [ 'init', '-q' ],
    [ 'add',  '.' ],
    [
        '-c',     'user.name=t', '-c', 'user.email=t@t',
        'commit', '-q',          '-m', 'fixture'
    ],
    )
{
    system( $git, '-C', $repo, @$cmd ) == 0 or die "git @$cmd failed";
}

my $grep = GrepCpan::Grep->new(
    config => {
        binaries => { git       => $git },
        cache    => { directory => $tmp->dirname . '/cache', version => '1' },
        gitrepo    => $repo,
        maxworkers => '1',
        nocache    => '1',
        limit      => {
            distros_per_page      => '30',
            files_git_run_bg      => '2000',
            files_per_search      => '60',
            search_context        => '5',
            search_context_distro => '10',
            search_context_file   => '60',
        },
        timeout => { grep_search => '900', user_search => '18' },
    }
);

sub distros_for($search) {
    my $query = $grep->do_search( search => $search );
    return [ sort map { $_->{distro} } $query->{results}->@* ];
}

is distros_for('\(\{\d+(,\d+)?\}'), ['Quant-Ok'],
    q[\d+ keeps its quantifier: '{1<}' is not a match];
is distros_for('\bOff\s*\('), [ 'Off-Spaced', 'Off-Tight' ],
    q[\bOff\s*\( finds a call with and without spaces];

# search strings arrive decoded from the request, files hold UTF-8 bytes
is distros_for("\x{1F600}"),        ['Unicode-Text'], 'an emoji query';
is distros_for("\x{65E5}\x{672C}"), ['Unicode-Text'], 'a CJK query';
is distros_for("caf\x{E9}"),        ['Unicode-Text'], 'an accented query';

is distros_for("pre\0fix"), [], 'a NUL does not cut the query short';

# the flavor comes from the characters, not from their UTF-8 bytes
sub flavors_for( $search, $name ) {
    my @flavors;
    my $grep_mock = mock 'GrepCpan::Grep' => (
        around => [
            run_git_cmd_limit => sub ( $orig, $self, %opts ) {
                push @flavors, $opts{cmd}->[2];    # grep -l <flavor>
                return $self->$orig(%opts);
            },
        ],
    );
    my $git_mock = mock 'Git::Repository' => (
        around => [
            run => sub ( $orig, $self, @cmd ) {
                push @flavors, grep {/^(?:--fixed-string|-P)$/} @cmd;
                return $self->$orig(@cmd);
            },
        ],
    );
    is distros_for($search), ['Unicode-Text'], "$name finds its match";
    return \@flavors;
}

is flavors_for( "caf\x{E9}", 'an accented word' ),
    [ '--fixed-string', '--fixed-string' ],
    'an accented word runs as a fixed string';
is flavors_for( "\x{65E5}\x{672C}", 'a CJK word' ),
    [ '--fixed-string', '--fixed-string' ],
    'a CJK word runs as a fixed string';
is flavors_for( "caf\x{E9}.", 'an accented regex' ), [ '-P', '-P' ],
    'an accented regex runs as PCRE';

done_testing;
