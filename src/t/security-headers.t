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

my $test = Plack::Test->create( grepcpan->to_app );

my %expected = (
    'X-Frame-Options'        => 'SAMEORIGIN',
    'X-Content-Type-Options' => 'nosniff',
    'Referrer-Policy'        => 'strict-origin-when-cross-origin',
    'Permissions-Policy'     => 'geolocation=(), microphone=(), camera=()',
    'X-Permitted-Cross-Domain-Policies' => 'none',
);

for my $path (qw{/ /about /faq /api /source-code}) {
    my $res = $test->request( GET $path );
    ok $res->is_success, "GET $path is successful";
    ok defined $res->header('Content-Security-Policy'), "GET $path: CSP";
    for my $name ( sort keys %expected ) {
        is $res->header($name), $expected{$name}, "GET $path: $name";
    }
}

# The recent-searches cookie is read on the server only: HttpOnly and SameSite=Lax.
my $res = $test->request( GET '/search?q=strict' );
ok $res->is_success, 'GET /search is successful';
my ($cookie) = grep {
    /\A\Q@{[ grepcpan::config()->{grepcpan}{cookie}{history_name} ]}\E=/
} $res->header('Set-Cookie');
ok defined $cookie, 'the search sets the recent-searches cookie';
like $cookie, qr/;\s*HttpOnly/i,     'the cookie is HttpOnly';
like $cookie, qr/;\s*SameSite=Lax/i, 'the cookie is SameSite=Lax';
is $res->header('X-Content-Type-Options'), 'nosniff', 'GET /search: nosniff';

done_testing;
