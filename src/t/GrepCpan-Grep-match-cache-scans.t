use v5.36;

use strict;
use warnings;

use Test2::V0;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

use File::Temp ();
use File::Path ();
use File::Spec ();

# a search runs one 'git grep -l' when the cache is cold, none once warm,
# and two spellings of the same final command share one cache entry (#148)

my ($git) = grep { -x $_ } map {"$_/git"} File::Spec->path
    or skip_all 'missing git binary';

$grepcpan::VERSION = q[0.01];

my $tmp  = File::Temp->newdir( "grep-scans-XXXXXX", TMPDIR => 1 );
my $repo = $tmp->dirname . '/repo';

my %files = (
    'distros/F/Foo-Bar/lib/Foo/Bar.pm' => qq[my \$needle = 1;\n],
    'distros/F/Foo-Bar/t/basic.t'      => qq[ok \$needle;\n],
    'distros/O/Other/lib/Other.pm'     => qq[my \$needle = 2;\n],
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
        maxworkers => '4',     # a detaching child may still hold its slot
        nocache    => '0',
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

my @scans;
my $mock = mock 'GrepCpan::Grep' => (
    around => [
        run_git_cmd_limit => sub ( $orig, $self, %opts ) {
            push @scans, $opts{cmd};
            return $self->$orig(%opts);
        },
    ],
);

# the number of 'git grep -l' runs a search needs, and the distros it finds
sub search(%opts) {
    @scans = ();
    my $query = $grep->do_search( search => 'needle', %opts );
    return {
        scans   => scalar @scans,
        distros => [ sort map { $_->{distro} } $query->{results}->@* ],
    };
}

is search( search_distro => 'Foo::Bar' ),
    { scans => 1, distros => ['Foo-Bar'] },
    'a cold search runs git grep -l once';
is $scans[0], [qw{grep -l --fixed-string -e needle -- distros/F/Foo-Bar/*}],
    'that one run already carries the distro filter';

is search( search_distro => 'Foo::Bar' ),
    { scans => 0, distros => ['Foo-Bar'] },
    'the same search again runs no git grep -l';

is search( search_distro => 'Foo-Bar' ),
    { scans => 0, distros => ['Foo-Bar'] },
    'another spelling of the same distro reuses the cache';

is search(
    search_distro => 'Foo-Bar',
    filetype      => '*.pm',
    ignore_files  => 't/*'
    ),
    { scans => 1, distros => ['Foo-Bar'] },
    'a cold search with a filetype and ignored files runs git grep -l once';

is search(), { scans => 1, distros => [ 'Foo-Bar', 'Other' ] },
    'a cold search on every distro runs git grep -l once';

done_testing;
