use v5.36;

use Test2::V0;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use File::Temp ();

use GrepCpan::Grep;

# The distro placeholder 'in distro like ^App-.*' reaches git as a glob and
# the page keeps the distros it names: a run against the extracted CPAN.

my $tmp = File::Temp->newdir( "grep-XXXXXX", DIR => q[/tmp], UNLINK => 1 );

$grepcpan::VERSION = "0.01";

my $config = {
    'binaries' => { 'git'       => '/usr/bin/git' },
    'cache'    => { 'directory' => $tmp->dirname, 'version' => "0.$$" },
    'gitrepo'  => '/metacpan-cpan-extracted',
    'limit'    => {
        'distros_per_page'      => '30',
        'files_git_run_bg'      => '2000',
        'files_per_search'      => '60',
        'search_context'        => '5',
        'search_context_distro' => '10',
        'search_context_file'   => '60'
    },
    'maxworkers' => '2',
    'nocache'    => '0',
    'timeout'    => { 'grep_search' => '900', 'user_search' => '18' }
};

my $grep = GrepCpan::Grep->new( config => $config );

foreach my $qd ( '^Mojo-IOLoop-.*', 'Mojo::IOLoop::*' ) {
    my $query = $grep->do_search( search => 'package', search_distro => $qd );
    my @distros = map { $_->{distro} } $query->{results}->@*;
    ok scalar @distros, "distro filter '$qd' finds results"
        or diag explain $query;
    is [ grep { !m{^Mojo-IOLoop-} } @distros ], [],
        "distro filter '$qd' keeps Mojo-IOLoop-* only"
        or diag explain \@distros;
}

done_testing;
