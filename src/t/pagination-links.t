use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use FindBin qw($Bin);
use Template;
use URI;

# Render _pagination.tt and decode each href the way a browser does: every link must keep the
# search query. The URL plugin already writes "&amp;" between parameters, so a second
# html filter turned it into "&amp;amp;" and page 2 lost the query.
my $tt = Template->new(
    INCLUDE_PATH => "$Bin/../views",
    START_TAG    => quotemeta('<%'),
    END_TAG      => quotemeta('%>'),
    ANYCASE      => 1,
) or die Template->error;

my $search = q{Mojo::Base "><svg onload=alert()>};

my $out = '';
$tt->process(
    'main/_pagination.tt',
    {
        page   => 12,
        search => $search,
        qft    => '*.pm, *.t',
        qd     => '',
        query  => { results => [1], match => { distros => 1000 } },
    },
    \$out,
) or die $tt->error;

my @hrefs = $out =~ m{href="(/search\?[^"]*)"}g;
ok scalar @hrefs >= 3, 'pagination renders page links';

unlike $out, qr/&amp;amp;/, 'no double-escaped ampersand';
unlike $out, qr/<svg/,      'the query is not emitted raw';

for my $href (@hrefs) {
    ( my $decoded = $href ) =~ s/&amp;/&/g;
    my %param = URI->new($decoded)->query_form;
    is $param{q},   $search,     "$decoded keeps the search query";
    is $param{qft}, '*.pm, *.t', "$decoded keeps the file filter";
    like $param{p}, qr/\A\d+\z/, "$decoded has a page number";
}

done_testing;
