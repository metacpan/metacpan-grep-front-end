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

# default-excludes=1 opts into the common exclude rules; nothing else does

my $rules = grepcpan::config()->{'grepcpan'}->{'default_ignore_files'};
ok length $rules, 'config.yml holds default_ignore_files';

{
    my $js = "$FindBin::Bin/../public/javascripts/grepcpan.js";
    open my $fh, '<', $js or die "$js: $!";
    my ($list) = map { m{defaultIgnoreList:\s*"([^"]+)"} ? $1 : () } <$fh>;
    is $rules, $list, 'config.yml and grepcpan.js hold the same rules';
}

my $test = Plack::Test->create( grepcpan->to_app );

my $files_for = sub {
    my ($query) = @_;
    my $res = $test->request( GET "/api/search?q=Mojo&qd=Mojo-ACME$query" );
    ok $res->is_success, "[GET /api/search ...$query] successful";
    my $json = JSON::MaybeXS::decode_json( $res->content );
    return [ map { $_->{files}->@* } $json->{results}->@* ];
};

my $excluded
    = qr{^(?:META\.|Build\.PL$|t/|cpanfile|README$|Changes$|MANIFEST)};

my $files = $files_for->('');
ok scalar( grep { $_ =~ $excluded } @$files ),
    'an API call without default-excludes keeps every file'
    or diag explain $files;

$files = $files_for->('&default-excludes=1');
ok scalar @$files, 'default-excludes=1 still finds files';
is [ grep { $_ =~ $excluded } @$files ], [],
    'default-excludes=1 drops the common exclude rules';

$files = $files_for->('&default-excludes=1&qifl=*.pm');
ok scalar( grep { $_ eq 'README' } @$files ),
    'an explicit qifl wins over default-excludes'
    or diag explain $files;

{
    my $res = $test->request(
        GET '/search?q=Mojo&qd=Mojo-ACME&default-excludes=on' );
    ok $res->is_success, '[GET /search with the checkbox, no JS] successful';
    like $res->content, qr{name="qifl"[^>]+value="\*\.PL, /t/\*},
        'the form shows the rules that were applied';
}

done_testing;
