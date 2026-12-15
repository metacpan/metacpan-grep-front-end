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
    'distros/O/Off-Tight/lib/Off/Tight.pm'   => qq[Off(1);\n],
    'distros/O/Off-Spaced/lib/Off/Spaced.pm' => qq[Off  (1);\n],
);

foreach my $path ( sort keys %files ) {
    my $full = "$repo/$path";
    File::Path::make_path( $full =~ s{/[^/]+$}{}r );
    open( my $fh, '>', $full ) or die "Cannot write $full: $!";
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

done_testing;
