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

my $home = $test->request( GET '/' );
ok $home->is_success, 'GET / is successful';

# Every local <link href> in the page head resolves: no dead feed or descriptor.
my ($head) = $home->content =~ m{<head>(.*?)</head>}s;
my @hrefs = $head =~ m{<link\b[^>]*\shref="(/[^"]*)"}g;
ok scalar @hrefs, 'the head links local files';
for my $href (@hrefs) {
    ok $test->request( GET $href )->is_success, "GET $href is successful";
}

like $head, qr{<link rel="search" href="/static/opensearch\.xml"},
    'the head links the OpenSearch descriptor';

my $xml = $test->request( GET '/static/opensearch.xml' )->content;
like $xml,
    qr{<Url type="text/html" template="https://grep\.metacpan\.org/search\?q=\{searchTerms\}"/>},
    'the descriptor searches grep::metacpan';

done_testing;
