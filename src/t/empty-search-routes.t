use strict;
use warnings;

BEGIN {
    use FindBin;
    unshift @INC, $FindBin::Bin . "/lib";
}

use Test::Grep::MetaCPAN;

use grepcpan;
use Test2::Bundle::Extended;
use Plack::Test;
use HTTP::Request::Common;
use JSON::MaybeXS ();

# an empty query answers at once on both routes, without a git grep
my $test = Plack::Test->create( grepcpan->to_app );

for my $q ( '', '%20%20' ) {
    my $res = $test->request( GET "/search?q=$q" );
    ok $res->is_success, "[GET /search?q=$q] successful";
    like $res->content, qr{Found <b>0</b> distributions},
        "[GET /search?q=$q] reports no match";

    $res = $test->request( GET "/api/search?q=$q" );
    ok $res->is_success, "[GET /api/search?q=$q] successful";
    my $json = JSON::MaybeXS::decode_json( $res->content );
    is $json->{results}, [], "[GET /api/search?q=$q] has no results";
    is $json->{search_in_progress}, 0,
        "[GET /api/search?q=$q] is not in progress";
}

done_testing;
