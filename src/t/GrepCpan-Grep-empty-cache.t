use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;
use Git::Repository ();
use File::Temp ();
use File::Path ();

# Locate a git binary.
my $git_bin;
foreach my $c (
    qw{ /opt/homebrew/bin/git /usr/local/cpanel/3rdparty/bin/git /usr/bin/git }
    )
{
    next unless -x $c;
    $git_bin = $c;
    last;
}
$git_bin ||= do { my $g = qx{which git}; chomp $g; $g };
skip_all("no git binary available") unless $git_bin && -x $git_bin;

$grepcpan::VERSION = '1.00';

my $tmp    = File::Temp->newdir( "grep-empty-XXXXXX", DIR => '/tmp', UNLINK => 1 );
my $tmpdir = $tmp->dirname;

my $cache_dir = "$tmpdir/cache";
File::Path::make_path($cache_dir);

# Build a tiny real repo with a distros/ layout so a real `git grep` works.
my $repo = "$tmpdir/repo";
File::Path::make_path("$repo/distros/A/Alpha/lib");
open( my $fh, '>', "$repo/distros/A/Alpha/lib/Alpha.pm" ) or die $!;
print {$fh} "package Alpha;\nmy \$needle = 'FINDME';\n1;\n";
close $fh;

Git::Repository->run( 'init', '-q', $repo );
my $r = Git::Repository->new( work_tree => $repo, { git => $git_bin } );
$r->run( 'config', 'user.email',        'test@example.com' );
$r->run( 'config', 'user.name',         'Test' );
$r->run( 'config', 'advice.ignoredHook', 'false' );    # quiet stderr hint
$r->run( 'add', '-A' );
$r->run( 'commit', '-q', '-m', 'init' );

my $config = {
    'binaries' => { 'git' => $git_bin },
    'cache'    => { 'directory' => $cache_dir, 'version' => '1.00' },
    'gitrepo'  => $repo,
    'maxworkers' => '2',
    'nocache'    => '0',
    'limit'      => { 'files_git_run_bg' => '2000', 'files_per_search' => '60' },
    'timeout'    => { 'grep_search' => '900', 'user_search' => '18' },
};

my $cmd = [ 'grep', '-l', '--fixed-string', '-e', 'FINDME', '--', 'distros/' ];

# --- Fresh empty cache file: search still in progress -> return [] ---
{
    my $grep = GrepCpan::Grep->new( config => $config );
    $grep->{cache} = $cache_dir;
    $grep->{git}   = $r;

    my $cache_file = "$cache_dir/fresh.cache";
    open( my $c, '>', $cache_file ) or die $!;    # empty file, current mtime
    close $c;
    ok -e $cache_file && -z $cache_file, 'fresh cache file exists and is empty';

    my $out = $grep->run_git_cmd_limit(
        cache_file       => $cache_file,
        cmd              => $cmd,
        limit            => 10,
        limit_bg_process => 100,
    );

    is $out, [], 'fresh empty cache reports in-progress (empty result), no re-run';
    ok -e $cache_file, 'fresh empty cache file left untouched';
}

# --- Stale empty cache file: interrupted run -> drop it and re-run ---
{
    my $grep = GrepCpan::Grep->new( config => $config );
    $grep->{cache} = $cache_dir;
    $grep->{git}   = $r;

    my $cache_file = "$cache_dir/stale.cache";
    open( my $c, '>', $cache_file ) or die $!;    # empty file
    close $c;

    # backdate mtime well beyond the grep_search timeout (900s)
    my $old = time() - ( 2 * 3600 );
    utime( $old, $old, $cache_file ) or die "utime failed: $!";
    ok -z $cache_file, 'stale cache file is empty';

    my $out = $grep->run_git_cmd_limit(
        cache_file       => $cache_file,
        cmd              => $cmd,
        limit            => 10,
        limit_bg_process => 100,
    );

    # The interrupted (stale, empty) run must NOT be served as an empty
    # result: the search re-runs and finds the matching file.
    isnt $out, [], 'stale empty cache is not served as empty result';
    my @matches = grep { m{Alpha\.pm} } @$out;
    ok scalar(@matches), 'stale empty cache triggers a real re-run that finds matches'
        or diag explain $out;
}

done_testing;
