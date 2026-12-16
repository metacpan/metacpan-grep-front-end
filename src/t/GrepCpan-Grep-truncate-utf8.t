use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

use File::Temp ();
use File::Path ();
use File::Spec ();

# do_search returns code lines as characters, cut at 250 of them

my ($git) = grep { -x $_ } map {"$_/git"} File::Spec->path
    or skip_all 'missing git binary';

$grepcpan::VERSION = q[0.01];

my $tmp  = File::Temp->newdir( "grep-truncate-XXXXXX", TMPDIR => 1 );
my $repo = $tmp->dirname . '/repo';

# 'a' x 249 puts the byte cut at 250 inside the first 2-byte 'é'
my $long = ( 'a' x 249 ) . ( "\x{E9}" x 20 );
my $path = "$repo/distros/L/Long-Line/lib/Long/Line.pm";
File::Path::make_path( $path =~ s{/[^/]+$}{}r );
open( my $fh, '>:encoding(UTF-8)', $path ) or die "Cannot write $path: $!";
print {$fh} "my \$short = 'caf\x{E9}';\n$long\n";
close $fh;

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

my $query = $grep->do_search( search => 'aaaa' );
my @lines = split /\n/, $query->{results}[0]{matches}[0]{blocks}[0]{code};

is \@lines,
    [ "my \$short = 'caf\x{E9}';", substr( $long, 0, 250 ) . '...' ],
    'lines are decoded, and the long one keeps 250 characters';

done_testing;
