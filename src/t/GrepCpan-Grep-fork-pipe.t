use v5.36;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;
use Git::Repository ();
use File::Temp      ();
use File::Path      ();
use POSIX           ();
use Time::HiRes     ();

my $git_bin = ( grep { -x $_ } qw{ /usr/bin/git /opt/homebrew/bin/git } )[0];
skip_all("no git binary available") unless $git_bin;

my $tmp
    = File::Temp->newdir( "grep-pipe-XXXXXX", DIR => '/tmp', UNLINK => 1 );
my $tmpdir    = $tmp->dirname;
my $cache_dir = "$tmpdir/cache";
File::Path::make_path($cache_dir);

sub write_file ( $file, $content ) {
    open( my $fh, '>', $file ) or die "cannot write $file: $!";
    print {$fh} $content;
    close($fh) or die "cannot close $file: $!";
}

# a repository with enough matching files to overflow the pipe buffer
my $repo = "$tmpdir/repo";
foreach my $i ( 1 .. 3000 ) {
    my $dir = "$repo/distros/A/Dist-$i/lib";
    File::Path::make_path($dir);
    write_file( "$dir/Mod.pm", "FINDME $i\n" );
}
Git::Repository->run( 'init', '-q', $repo );
my $r = Git::Repository->new( work_tree => $repo, { git => $git_bin } );
$r->run( 'add', '-A' );
$r->run( '-c', 'user.email=test@example.com', '-c', 'user.name=Test',
    'commit', '-q', '-m', 'init' );

my $config = {
    'binaries'   => { 'git'       => $git_bin },
    'cache'      => { 'directory' => $cache_dir, 'version' => '1.00' },
    'gitrepo'    => $repo,
    'maxworkers' => '2',
    'nocache'    => '0',
    'timeout'    => { 'grep_search' => '30', 'user_search' => '4' },
};

my $grep = GrepCpan::Grep->new( config => $config );
$grep->{cache} = $cache_dir;
$grep->{git}   = $r;

my $cmd
    = [ 'grep', '-l', '--fixed-string', '-e', 'FINDME', '--', 'distros/' ];

{
    note "a child that dies before writing to the pipe";
    my $t0  = Time::HiRes::time();
    my $out = $grep->run_git_cmd_limit(
        cmd     => $cmd,
        limit   => 10,
        pre_run => sub { POSIX::_exit(3) },
    );
    my $elapsed = Time::HiRes::time() - $t0;

    is $out, [], 'no lines from a child that died';
    ok $elapsed < 2,
        'the parent sees EOF at once, without waiting for the alarm'
        or diag "returned after $elapsed s";
    is alarm(0), 0, 'no alarm left pending';
}

{
    note "the parent stops reading before the child is done writing";
    foreach my $run ( 1 .. 20 ) {
        my $cache_file = "$cache_dir/run-$run.cache.raw";
        my $out        = $grep->run_git_cmd_limit(
            cache_file       => $cache_file,
            cmd              => $cmd,
            limit            => 1,
            limit_bg_process => 5000,
        );
        is scalar @$out, 1, "run $run: the parent got its one line";

       # the detached child keeps writing the cache file once the pipe is gone
        my $last = '';
        foreach ( 1 .. 50 ) {
            my @lines;
            if ( open( my $fh, '<', $cache_file ) ) { @lines = <$fh> }
            chomp( $last = $lines[-1] // '' );
            last if $last eq GrepCpan::Grep::END_OF_FILE_MARKER();
            Time::HiRes::sleep(0.1);
        }
        is $last, GrepCpan::Grep::END_OF_FILE_MARKER(),
            "run $run: the child finished the cache file";
    }
}

1 while waitpid( -1, POSIX::WNOHANG() ) > 0;

done_testing;
