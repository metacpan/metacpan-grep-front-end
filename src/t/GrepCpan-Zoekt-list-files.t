package main;

use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Zoekt;
use Cpanel::JSON::XS ();
use File::Path       ();
use File::Temp       ();

# list_files returns a list only when it is the one git grep would give

my $head = 'a' x 40;

# the work tree: distros/A/B/link.pm is a symlink
my $root = File::Temp->newdir( 'zoekt-root-XXXXXX', TMPDIR => 1 );
File::Path::make_path("$root/distros/A/B");
symlink( 'a.pm', "$root/distros/A/B/link.pm" ) or die $!;
my $json = Cpanel::JSON::XS->new->utf8;

# a fake HTTP::Tiny: answers each path from %reply, and counts the calls
package FakeHTTP {

    sub new ( $class, %reply ) {
        return bless { reply => \%reply, calls => 0 }, $class;
    }
    sub timeout ( $self, $t ) { $self->{timeout} = $t }

    sub post ( $self, $url, $args ) {
        $self->{calls}++;
        my ($path) = $url =~ m{(/api/\w+)$};
        my $reply = $self->{reply}{$path};
        return $reply if ref $reply eq 'HASH' && exists $reply->{status};
        return {
            success => 1,
            status  => 200,
            content => $json->encode($reply)
        };
    }
}

sub listed ( $version = $head ) {
    return {
        List => {
            Repos => [
                {
                    Repository => {
                        Branches =>
                            [ { Name => 'HEAD', Version => $version } ]
                    }
                }
            ]
        }
    };
}

sub zoekt_with (%result) {
    my $http = FakeHTTP->new(
        '/api/list'   => listed(),
        '/api/search' => { Result => {%result} },
    );
    return (
        GrepCpan::Zoekt->new(
            url  => 'http://zoekt',
            root => $root,
            http => $http
        ),
        $http
    );
}

my @three
    = map { { FileName => "distros/A/B/$_.pm", Version => $head } } qw{c a b};

my ($zoekt) = zoekt_with( Files => [@three] );
is $zoekt->list_files( 'q', $head, 10 ),
    [ map {"distros/A/B/$_.pm"} qw{a b c} ], 'a complete list, sorted';

($zoekt) = zoekt_with( Files => undef );
is $zoekt->list_files( 'q', $head, 10 ), [], 'no match: Files is null';

foreach my $cut ( [ FilesSkipped => 5 ], [ ShardsSkipped => 1 ],
    [ Crashes => 1 ], )
{
    ($zoekt) = zoekt_with( Files => [@three], @$cut );
    like warnings {
        is $zoekt->list_files( 'q', $head, 10 ), undef,
            "$cut->[0]: a short list is not complete"
    }, [qr/zoekt search was cut short/], '  with a warning';

    ($zoekt) = zoekt_with( Files => [@three], @$cut );
    is $zoekt->list_files( 'q', $head, 2 ),
        [ map {"distros/A/B/$_.pm"} qw{a b c} ],
        "$cut->[0]: a list longer than the limit is still usable";
}

($zoekt) = zoekt_with(
    Files => [
        @three, { FileName => "distros/A/B/\x{442}.pm", Version => $head }
    ]
);
is $zoekt->list_files( 'q', $head, 10 ), undef,
    'a non-ASCII path goes to git grep, which quotes it';
($zoekt)
    = zoekt_with( Files =>
        [ { FileName => "distros/A/B/caf\x{fffd}.pm", Version => $head } ] );
is $zoekt->list_files( 'q', $head, 10 ), undef,
    'a path zoekt could not decode goes to git grep';

($zoekt)
    = zoekt_with( Files =>
        [ @three, { FileName => 'distros/A/B/link.pm', Version => $head } ] );
is $zoekt->list_files( 'q', $head, 10 ),
    [ map {"distros/A/B/$_.pm"} qw{a b c} ],
    'a symlink is left out, as git grep does';
($zoekt) = zoekt_with(
    Files =>
        [ @three, { FileName => 'distros/A/B/link.pm', Version => $head } ],
    FilesSkipped => 1
);
like warnings {
    is $zoekt->list_files( 'q', $head, 3 ), undef,
        '  and a cut list is checked without it'
}, [qr/cut short/], '  with a warning';

($zoekt)
    = zoekt_with( Files =>
        [ @three, { FileName => 'distros/A/B/d.pm', Version => 'b' x 40 } ] );
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        'a file from another commit: the index changed during the search'
}, [qr/index changed/], '  with a warning';

foreach my $name ( 'a"b.pm', 'c\\d.pm', "t\tx.pm" ) {
    ($zoekt)
        = zoekt_with(
        Files => [ { FileName => "distros/A/B/$name", Version => $head } ] );
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        "git quotes the path $name: git grep lists it";
}

($zoekt) = zoekt_with( Files => { FileName => 'distros/A/B/a.pm' } );
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef, 'Files is not a list'
}, [qr/sent no Files list/], '  with a warning';

my $http = FakeHTTP->new( '/api/list' => listed(), '/api/search' => {} );
$zoekt = GrepCpan::Zoekt->new(
    url  => 'http://zoekt',
    root => $root,
    http => $http
);
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef, 'a reply with no Result'
}, [qr/sent no Result/], '  with a warning';

$http  = FakeHTTP->new( '/api/list' => listed(), '/api/search' => [] );
$zoekt = GrepCpan::Zoekt->new(
    url  => 'http://zoekt',
    root => $root,
    http => $http
);
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        'a reply that is not an object'
}, [qr/sent no JSON object/], '  with a warning';

$http  = FakeHTTP->new( '/api/list' => listed( 'b' x 40 ) );
$zoekt = GrepCpan::Zoekt->new(
    url  => 'http://zoekt',
    root => $root,
    http => $http
);
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        'an index at another commit'
}, [qr/zoekt index is not at HEAD/], '  with a warning';

$http  = FakeHTTP->new( '/api/list' => listed( substr( $head, 0, 7 ) ) );
$zoekt = GrepCpan::Zoekt->new(
    url  => 'http://zoekt',
    root => $root,
    http => $http
);
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        'a short commit id does not match'
}, [qr/not at HEAD/], '  with a warning';

$http = FakeHTTP->new(
    '/api/list' => { success => 0, status => 599, reason => 'timeout' } );
$zoekt = GrepCpan::Zoekt->new(
    url  => 'http://zoekt',
    root => $root,
    http => $http
);
like warnings {
    is $zoekt->list_files( 'q', $head, 10 ), undef,
        'the server does not answer'
}, [qr{zoekt /api/list failed: 599}], '  with a warning';
is $http->{timeout},                     2,     '  /api/list waits 2 s';
is $zoekt->list_files( 'q', $head, 10 ), undef, 'the next search';
is $http->{calls}, 1, '  does not call the server again for a while';

$zoekt->retry_at(0);
like warnings { $zoekt->list_files( 'q', $head, 10 ) }, [qr/failed/],
    'after the wait, it calls the server again';
is $http->{calls}, 2, '  once';

done_testing;
