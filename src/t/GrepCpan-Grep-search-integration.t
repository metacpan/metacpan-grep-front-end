use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

use File::Temp ();
use File::Path ();
use File::Spec ();

# do_search end to end on a small git repository: filters, flags, blocks

my ($git) = grep { -x $_ } map {"$_/git"} File::Spec->path
    or skip_all 'missing git binary';

$grepcpan::VERSION = q[0.01];

my $tmp  = File::Temp->newdir( "grep-search-XXXXXX", TMPDIR => 1 );
my $repo = $tmp->dirname . '/repo';

my $filler = join '', map {"# line $_\n"} 1 .. 15;
my %files  = (
    'distros/F/Foo-Bar/lib/Foo/Bar.pm' => <<'PERL',
package Foo::Bar;

use strict;
use warnings;

sub new {
    my ($class, %args) = @_;
    return bless \%args, $class;
}

sub hello {
    my ($self) = @_;
    return "Hello, World!";
}

sub process_data {
    my ($self, $data) = @_;
    return $data * 2;
}

1;
PERL
    'distros/F/Foo-Bar/lib/Foo/Utils.pm' => <<'PERL',
package Foo::Utils;

use strict;
use warnings;

sub hello {
    return "Hello from Utils";
}

1;
PERL
    'distros/F/Foo-Bar/t/basic.t' => <<'PERL',
use strict;
use warnings;
use Test::More;

my $obj = Foo::Bar->new();
is $obj->hello(), "Hello, World!", "hello works";

done_testing;
PERL
    'distros/B/Baz-Qux/lib/Baz/Qux.pm' => <<'PERL',
package Baz::Qux;

use strict;
use warnings;

sub hello {
    my ($self) = @_;
    return "Hello from Baz::Qux";
}

1;
PERL
    'distros/M/Multi-Match/lib/Multi.pm' => <<"PERL",
package Multi;

sub alpha {
    return "alpha target_keyword here";
}

$filler
sub beta {
    return "beta target_keyword here";
}

1;
PERL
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
            search_context        => '3',
            search_context_distro => '10',
            search_context_file   => '60',
        },
        timeout => { grep_search => '30', user_search => '10' },
    }
);

# one row per block: "distro file start_at matchlines"
sub blocks_for (%opts) {
    my $query = $grep->do_search(%opts);
    return [
        map {
            my $distro = $_->{distro};
            map {
                my $file = $_->{file};
                map {"$distro $file $_->{start_at} @{ $_->{matchlines} }"}
                    $_->{blocks}->@*
            } $_->{matches}->@*
        } $query->{results}->@*
    ];
}

sub counts_for (%opts) {
    my $query = $grep->do_search(%opts);
    return [ $query->{match}{distros}, $query->{match}{files} ];
}

is blocks_for( search => 'hello' ),
    [ 'Baz-Qux lib/Baz/Qux.pm 3 6', 'Foo-Bar lib/Foo/Bar.pm 8 11' ],
    'the overview shows one file per distro, a module first';
is counts_for( search => 'hello' ), [ 2, 4 ],
    'the counts cover every matching file';

is blocks_for( search => 'HELLO' ), [], 'the search is case sensitive';
is blocks_for( search => 'HELLO', caseinsensitive => 1 ),
    [ 'Baz-Qux lib/Baz/Qux.pm 3 6 8', 'Foo-Bar lib/Foo/Bar.pm 8 11 13' ],
    'qci matches every case';

is blocks_for( search => 'process_\w+' ),
    ['Foo-Bar lib/Foo/Bar.pm 13 16'], 'a PCRE search';

is blocks_for( search => 'hello', search_distro => 'Foo-Bar' ),
    [
    'Foo-Bar lib/Foo/Bar.pm 1 11',
    'Foo-Bar lib/Foo/Utils.pm 1 6',
    'Foo-Bar t/basic.t 1 6',
    ],
    'a distro filter lists every file of the distro';
is $grep->do_search( search => 'hello', search_distro => 'Foo-Bar' )
    ->{is_a_known_distro}, 1, 'the distro is known';
is blocks_for( search => 'hello', search_distro => 'Nope' ), [],
    'an unknown distro matches nothing';

is blocks_for(
    search        => 'process_data',
    search_distro => 'Foo-Bar',
    search_file   => 'lib/Foo/Bar.pm'
    ),
    ['Foo-Bar lib/Foo/Bar.pm 1 16'], 'a file filter keeps that file only';

is blocks_for( search => 'target_keyword' ),
    [ 'Multi-Match lib/Multi.pm 1 4', 'Multi-Match lib/Multi.pm 21 24' ],
    'two distant matches give two blocks';

is blocks_for( search => 'hello', filetype => '*.t' ),
    ['Foo-Bar t/basic.t 3 6'], 'a filetype filter';
is counts_for( search => 'hello', ignore_files => '*.t' ), [ 2, 3 ],
    'ignore_files drops the test file';

is blocks_for( search => 'hello', page => 99 ), [],
    'a page past the end is empty';
is counts_for( search => 'xyzzy' ), [ 0, 0 ], 'no match';

like $grep->do_search( search => '(unclosed' )->{adjusted_request}{q}{error},
    qr/^Invalid regular expression/, 'an invalid regex is reported';

done_testing;
