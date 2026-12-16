use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

use File::Temp ();
use File::Path ();
use File::Spec ();

# adjusted_request tells a caller (the /api/search JSON, the /search alerts)
# which input was rejected: two requests that build the same git command share
# a cache, and each must still get its own adjustments

my ($git) = grep { -x $_ } map {"$_/git"} File::Spec->path
    or skip_all 'missing git binary';

$grepcpan::VERSION = q[0.01];

my $tmp  = File::Temp->newdir( "grep-adjusted-XXXXXX", TMPDIR => 1 );
my $repo = $tmp->dirname . '/repo';

my $file = "$repo/distros/F/Foo-Bar/lib/Foo/Bar.pm";
File::Path::make_path( $file =~ s{/[^/]+$}{}r );
open( my $fh, '>', $file ) or die "Cannot write $file: $!";
print {$fh} "package Foo::Bar;\nsub hello { 1 }\n1;\n";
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
        nocache    => '0',
        limit      => {
            distros_per_page      => '30',
            files_git_run_bg      => '2000',
            files_per_search      => '60',
            search_context        => '3',
            search_context_distro => '10',
            search_context_file   => '60',
        },
        timeout => { grep_search => '30', user_search => '10' },
    }
);

sub adjusted_for (%opts) {
    return $grep->do_search( search => 'hello', %opts )->{adjusted_request};
}

# an invalid ignore list adds no git rule: same git command as no list at all
is adjusted_for(), {}, 'a clean search has no adjustment';
like adjusted_for( ignore_files => '$$$' ),
    { qifl => { error => qr/^Incorrect ignore files/, value => '$$$' } },
    'an invalid ignore list is reported after a clean search';
is adjusted_for( ignore_files => '' ), {},
    'a clean search after an invalid ignore list has no adjustment';

# an invalid rule is dropped from the filetype: same git command as '*.pm'
is adjusted_for( filetype => '*.pm' ), {},
    'a valid filetype has no adjustment';
like adjusted_for( filetype => '*.pm,<x>' ),
    { qft => { error => qr/^Incorrect search filter/, value => '*.pm' } },
    'an invalid filetype rule is reported after the valid filetype';

done_testing;
