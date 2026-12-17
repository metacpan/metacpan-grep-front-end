use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;
use GrepCpan::Zoekt;

use File::Temp       ();
use File::Path       ();
use File::Spec       ();
use HTTP::Tiny       ();
use IO::Socket::INET ();
use Time::HiRes      ();

# do_search gives the same results with and without a zoekt index

my %bin = map {
    my $name = $_;
    ( $name => ( grep { -x $_ } map {"$_/$name"} File::Spec->path )[0] )
} qw{git zoekt-git-index zoekt-webserver};
foreach my $name ( sort keys %bin ) {
    skip_all "missing $name binary" unless $bin{$name};
}

$grepcpan::VERSION = q[0.01];

my $tmp  = File::Temp->newdir( "grep-zoekt-XXXXXX", TMPDIR => 1 );
my $repo = $tmp->dirname . '/repo';

my %files = (
    'distros/F/Foo-Bar/lib/Foo/Bar.pm' =>
        qq{package Foo::Bar;\nuse strict;\n\nsub hello { "Hello, World!" }\n1;\n},
    'distros/F/Foo-Bar/lib/Test/Thing.pm' =>
        qq{package Test::Thing;\nuse strict;\nsub hello { 1 }\n1;\n},
    'distros/F/Foo-Bar/t/basic.t'    => qq{use strict;\nFoo::Bar->hello;\n},
    'distros/F/Foo-Bar/Makefile.PL'  => qq{use strict;\nWriteMakefile();\n},
    'distros/F/Foo-Bar/README.md'    => qq{Say hello: use strict\n},
    'distros/F/Foo-Barn/lib/Barn.pm' => qq{package Barn;\nuse strict;\n1;\n},
    'distros/B/Baz-Qux/lib/Baz/Qux.PM' =>
        qq{package Baz::Qux;\nuse strict;\nsub HELLO { 'x' }\n1;\n},
    'distros/B/Baz-Qux/script/run.pl' => qq{# say hello\nprint "hi";\n},
    'distros/U/Uni-Code/lib/Uni.pm'   =>
        qq{package Uni;\n# caf\xc3\xa9 d\xc3\xa9j\xc3\xa0 vu\nsub hello { 1 }\n1;\n},
    'distros/Z/Zip-Bin/data/blob.bin'  => "binaryword\0\x01\x02 binaryword\n",
    'distros/L/Latin-One/lib/Latin.pm' =>
        qq{package Latin;\n# caf\xe9 use strict\nsub hello { 'HELLO' }\n1;\n},
    "distros/R/Ru-Name/lib/\xd1\x82.pm" => qq{# uniqname\n},
    "distros/L/Latin-One/caf\xe9.txt"   => qq{uniqname\n},
    'distros/Q/Quote-Name/a"b.pm'       => qq{quotename\n},
    'distros/T/Tiny/lib/x'              => 'ab',
    'distros/F/Fold-Text/lib/Fold.pm'   =>
        "# \xc5\xbftrict \xc5\xbfweet \xe2\x84\xaaelvin\n",
    '.github/workflows/ci.yml' => qq{# use strict\nhello: 1\n},
);

foreach my $path ( sort keys %files ) {
    my $full = "$repo/$path";
    File::Path::make_path( $full =~ s{/[^/]+$}{}r );
    open( my $fh, '>:raw', $full ) or die "Cannot write $full: $!";
    print {$fh} $files{$path};
    close $fh;
}

sub git (@args) {
    system( $bin{git}, '-C', $repo, '-c', 'user.name=t', '-c',
        'user.email=t@t', @args ) == 0
        or die "git @args failed";
}

# git grep skips a symlink; zoekt indexes its target path as text
symlink( 'Foo/symtarget', "$repo/distros/F/Foo-Bar/lib/link.pm" ) or die $!;

git(qw{init -q});
git(qw{add .});
git(qw{commit -q -m fixture});

my $index = $tmp->dirname . '/index';
system( 'bin/zoekt-index', $repo, $index ) == 0
    or die "zoekt-index failed";

my $port = IO::Socket::INET->new(
    Listen    => 1,
    LocalAddr => '127.0.0.1',
    LocalPort => 0
)->sockport;

# start zoekt-webserver with no shell; its log goes to /dev/null
open( my $saved_err, '>&', \*STDERR )    or die "dup STDERR: $!";
open( STDERR,        '>',  '/dev/null' ) or die "STDERR: $!";
my $server = open(
    my $server_out,    '-|',          $bin{'zoekt-webserver'},
    '-index',          $index,        '-listen',
    "127.0.0.1:$port", '-html=false', '-rpc'
) or die "zoekt-webserver: $!";
open( STDERR, '>&', $saved_err ) or die "restore STDERR: $!";

# do_search forks: only this process stops the server
my $test_pid = $$;
END { kill 'TERM', $server if $server && $$ == $test_pid }

my $url  = "http://127.0.0.1:$port";
my $http = HTTP::Tiny->new( timeout => 1 );
foreach ( 1 .. 100 ) {
    last if $http->post("$url/api/list")->{success};
    Time::HiRes::sleep(0.1);
}

my %config = (
    binaries   => { git       => $bin{git} },
    cache      => { directory => $tmp->dirname . '/cache', version => '1' },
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
);

my $with_git   = GrepCpan::Grep->new( config => {%config}, zoekt => 0 );
my $with_zoekt = GrepCpan::Grep->new(
    config => {%config},
    zoekt  => GrepCpan::Zoekt->new( url => $url, root => $repo )
);

# count the searches zoekt answered, to prove the zoekt path ran
my $answered   = 0;
my $list_files = \&GrepCpan::Zoekt::list_files;
no warnings 'redefine';
*GrepCpan::Zoekt::list_files = sub (@args) {
    my $files = $list_files->(@args);
    $answered++ if $files;
    return $files;
};
use warnings 'redefine';

# every file, block and count of a search
sub results ( $grep, %opts ) {
    my $query = $grep->do_search(%opts);
    return [
        $query->{match}{distros},
        $query->{match}{files},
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

sub same_results ( $name, %opts ) {
    my $expect = results( $with_git, %opts );
    $answered = 0;
    my $got = results( $with_zoekt, %opts );
    my $uses_zoekt
        = GrepCpan::Grep::_get_git_grep_flavor( $opts{search} ) eq
        q{--fixed-string}
        && length( $opts{search} ) >= 3
        && !( $opts{caseinsensitive}
        && $opts{search} =~ m{[^\x00-\x7f]|[kKsS]} );
    is $got, $expect, $name;
    is $answered ? 1 : 0, $uses_zoekt ? 1 : 0,
        $uses_zoekt ? "  zoekt answered" : "  git grep answered";
}

foreach my $search (
    'use strict',     'hello',   'Hello',   'HELLO',
    'Foo::Bar',       q{"Hello}, 'strict;', "caf\x{e9}",
    "D\x{c9}J\x{c0}", 'hi',      'hel+o',   'sweet',
    'kelvin',         'symtarget'
    )
{
    foreach my $ci ( 0, 1 ) {
        same_results(
            "search '$search' ci=$ci",
            search          => $search,
            caseinsensitive => $ci
        );
    }
}

my $defaults = '*.PL, /t/*, *.md, README, .git*, *.yml, /inc/*, MANIFEST*';
foreach my $search ( 'use strict', 'hello' ) {
    foreach my $filetype ( undef, '*.pm', '*.pm, *.t', '*.[pP][mM]', 'pl' ) {
        foreach my $ignore ( undef, $defaults, '*.t' ) {
            foreach my $distro ( undef, 'Foo-Bar', 'Foo::Bar', 'Foo*' ) {
                my $name = join ' ', "'$search'",
                    map { $_ // '-' } $filetype, $ignore, $distro;
                same_results(
                    $name,
                    search        => $search,
                    filetype      => $filetype,
                    ignore_files  => $ignore,
                    search_distro => $distro
                );
            }
        }
    }
}

is results( $with_zoekt, search => 'binaryword' ), [ 0, 0 ],
    'zoekt does not list a binary file';
is results( $with_git, search => 'binaryword' )->[1], 1, 'git grep lists it';

# git quotes a non-ASCII path or one with '"'; zoekt indexes a skipped file
# as 'NOT-INDEXED: contains binary content': git grep answers these
foreach my $search ( 'uniqname', 'quotename', 'contains', 'binary content',
    'few trigrams' )
{
    $answered = 0;
    is results( $with_zoekt, search => $search ),
        results( $with_git, search => $search ), "'$search': same results";
    is $answered, 0, '  git grep answered';
}

# more files than files_git_run_bg: git shows a first page and goes on in the
# background; zoekt answers at once with files_git_run_bg files, incomplete
my %small = (
    %config,
    limit =>
        { %{ $config{limit} }, files_per_search => 2, files_git_run_bg => 3 }
);
my $small_zoekt = GrepCpan::Grep->new(
    config => {%small},
    zoekt  => GrepCpan::Zoekt->new( url => $url, root => $repo )
);
foreach my $search ( 'use strict', 'hello' ) {
    ok results( $with_git, search => $search )->[1] > 3,
        "'$search' matches more than 3 files";
    $answered = 0;
    my $query = $small_zoekt->do_search( search => $search );
    is [
        @{$query}{qw{is_incomplete search_in_progress}},
        $query->{match}{files}
        ],
        [ 1, 0, 3 ],
        '  zoekt lists 3 files, flagged incomplete';
    is $answered, 1, '  zoekt answered';
}

# a commit after the index: the same object sees the new HEAD and git answers
File::Path::make_path("$repo/distros/N/New-One");
open( my $fh, '>', "$repo/distros/N/New-One/New.pm" ) or die $!;
print {$fh} "use strict;\n";
close $fh;
git(qw{add .});
git(qw{commit -q -m new});

my $fresh_git = GrepCpan::Grep->new( config => {%config}, zoekt => 0 );
$answered = 0;
my $warnings = warnings {
    is results( $with_zoekt, search => 'use strict' ),
        results( $fresh_git, search => 'use strict' ),
        'a stale index: same results';
};
is $answered, 0, '  git grep answered';
like $warnings, [qr/zoekt index is not at HEAD/], '  with a warning';

# the server is down: git grep answers
kill 'TERM', $server;
waitpid( $server, 0 );
undef $server;
my $down = GrepCpan::Grep->new(
    config => {%config},
    zoekt  => GrepCpan::Zoekt->new( url => $url, root => $repo )
);
$answered = 0;
$warnings = warnings {
    is results( $down, search => 'hello' ),
        results( $fresh_git, search => 'hello' ),
        'the server is down: same results';
};
is $answered, 0, '  zoekt did not answer';
like $warnings, [qr/zoekt \/api\/list failed/], '  with a warning';

done_testing;
