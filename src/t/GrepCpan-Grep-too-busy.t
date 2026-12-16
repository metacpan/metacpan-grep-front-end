use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;
use Git::Repository ();
use File::Temp      ();
use File::Path      ();
use Fcntl           qw(:flock);
use POSIX           ();

my $git_bin = ( grep { -x $_ } qw{ /usr/bin/git /opt/homebrew/bin/git } )[0];
skip_all("no git binary available") unless $git_bin;

my $tmp
    = File::Temp->newdir( "grep-busy-XXXXXX", DIR => '/tmp', UNLINK => 1 );
my $tmpdir    = $tmp->dirname;
my $cache_dir = "$tmpdir/cache";
my $repo      = "$tmpdir/repo";
File::Path::make_path( $cache_dir, $repo );

Git::Repository->run( 'init', '-q', $repo );
my $r = Git::Repository->new( work_tree => $repo, { git => $git_bin } );
$r->run( '-c', 'user.email=test@example.com', '-c', 'user.name=Test',
    'commit', '-q', '--allow-empty', '-m', 'init' );

my $MAX_WORKERS = 2;
my $grep        = GrepCpan::Grep->new(
    config => {
        'binaries'   => { 'git'       => $git_bin },
        'cache'      => { 'directory' => $cache_dir, 'version' => '1.00' },
        'gitrepo'    => $repo,
        'maxworkers' => $MAX_WORKERS,
        'nocache'    => 1,
        'timeout'    => { 'grep_search' => '10', 'user_search' => '10' },
    }
);
$grep->{cache} = $cache_dir;
$grep->{git}   = $r;

# hold every worker slot so the child answers TOO_BUSY_MARKER
my @locks;
foreach my $id ( 1 .. $MAX_WORKERS ) {
    open( my $fh, '>', "$cache_dir/worker-id-$id" ) or die $!;
    flock( $fh, LOCK_EX | LOCK_NB ) or die "cannot lock worker $id";
    push @locks, $fh;
}
is $grep->check_if_a_worker_is_available(), undef, 'every worker is busy';

my $out = $grep->run_git_cmd_limit(
    cmd   => [ 'grep', '-l', '-e', 'nothing', '--', '.' ],
    limit => 10,
);

is $out,     [], 'too busy: no lines';
is alarm(0), 0,  'too busy: no alarm left pending';

1 while waitpid( -1, POSIX::WNOHANG() ) > 0;

done_testing;
