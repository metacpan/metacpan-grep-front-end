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

# Every local link of the content pages resolves.
for my $page (qw{/about /faq /api /source-code}) {
    my $res = $test->request( GET $page );
    ok $res->is_success, "GET $page is successful";
    my ($article) = $res->content =~ m{<article\b[^>]*>(.*?)</article>}s;
    ok defined $article, "$page has an article";
    my %seen;
    for my $href ( grep { !$seen{$_}++ } $article =~ m{\shref="(/[^"#]*)}g ) {
        ok $test->request( GET $href )->is_success, "$page links $href";
    }
}

done_testing;
