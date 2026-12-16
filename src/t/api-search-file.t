use strict;
use warnings;

BEGIN {
    use FindBin;
    unshift @INC, $FindBin::Bin . "/lib";
}

use Test::Grep::MetaCPAN;

use grepcpan;
use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Plack::Test;
use HTTP::Request::Common;
use JSON::MaybeXS ();

# /api/search honours f, the one file to show inside the distro qd
my $test = Plack::Test->create( grepcpan->to_app );

my $file = 'lib/Mojo/ACME/Key.pm';
my $res  = $test->request( GET "/api/search?q=package&qd=Mojo-ACME&f=$file" );
ok $res->is_success, '[GET /api/search with f] successful';

my $json  = JSON::MaybeXS::decode_json( $res->content );
my @files = map {
    map { $_->{file} }
        $_->{matches}->@*
} $json->{results}->@*;
is \@files, [$file], 'only the file named by f is returned'
    or diag( explain($json) );

done_testing;
