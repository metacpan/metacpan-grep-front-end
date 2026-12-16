use v5.36;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;
use Git::Repository ();
use File::Temp      ();
use File::Path      ();
use POSIX           ();

my $git_bin = ( grep { -x $_ } qw{ /usr/bin/git /opt/homebrew/bin/git } )[0];
skip_all("no git binary available") unless $git_bin;

my $tmp
    = File::Temp->newdir( "grep-stale-XXXXXX", DIR => '/tmp', UNLINK => 1 );
my $tmpdir    = $tmp->dirname;
my $cache_dir = "$tmpdir/cache";
my $repo      = "$tmpdir/repo";

sub write_file ( $file, $content ) {
    open( my $fh, '>', $file ) or die "cannot write $file: $!";
    print {$fh} $content;
    close($fh) or die "cannot close $file: $!";
}

File::Path::make_path( $cache_dir, "$repo/distros/A/Alpha/lib" );
write_file( "$repo/distros/A/Alpha/lib/Alpha.pm", "FINDME\n" );

Git::Repository->run( 'init', '-q', $repo );
my $r = Git::Repository->new( work_tree => $repo, { git => $git_bin } );
$r->run( 'add', '-A' );
$r->run( '-c', 'user.email=test@example.com', '-c', 'user.name=Test',
    'commit', '-q', '-m', 'init' );

my $GREP_SEARCH = 60;
my $grep        = GrepCpan::Grep->new(
    config => {
        'binaries'   => { 'git'       => $git_bin },
        'cache'      => { 'directory' => $cache_dir, 'version' => '1.00' },
        'gitrepo'    => $repo,
        'maxworkers' => '2',
        'nocache'    => '0',
        'timeout' => { 'grep_search' => $GREP_SEARCH, 'user_search' => '10' },
    }
);
$grep->{cache} = $cache_dir;
$grep->{git}   = $r;

my $EOF   = GrepCpan::Grep::END_OF_FILE_MARKER();
my $match = 'distros/A/Alpha/lib/Alpha.pm';
my $cmd
    = [ 'grep', '-l', '--fixed-string', '-e', 'FINDME', '--', 'distros/' ];

my $n = 0;

sub search_with_raw_cache ( $content, $age ) {
    my $cache_file = "$cache_dir/raw-" . ++$n . '.cache.raw';
    write_file( $cache_file, $content );
    my $mtime = time() - $age;
    utime( $mtime, $mtime, $cache_file ) or die "utime: $!";

    return $grep->run_git_cmd_limit(
        cache_file       => $cache_file,
        cmd              => $cmd,
        limit            => 10,
        limit_bg_process => 100,
    );
}

# an age past grep_search, below the 20 and 30 minutes used before
my $stale = 2 * $GREP_SEARCH;

is search_with_raw_cache( '', 0 ), [],
    'fresh empty file: the search is still running';

is search_with_raw_cache( "distros/Z/Partial/x.pm\n", 0 ),
    ['distros/Z/Partial/x.pm'],
    'fresh file without the end marker: the partial result';

is search_with_raw_cache( "distros/Z/Old/x.pm\n$EOF\n", 7200 ),
    [ 'distros/Z/Old/x.pm', $EOF ],
    'old file with the end marker: served from the cache';

is search_with_raw_cache( '', $stale ), [ $match, $EOF ],
    'stale empty file: the search runs again';

is search_with_raw_cache( "distros/Z/Partial/x.pm\n", $stale ),
    [ $match, $EOF ],
    'stale file without the end marker: the search runs again';

1 while waitpid( -1, POSIX::WNOHANG() ) > 0;

done_testing;
