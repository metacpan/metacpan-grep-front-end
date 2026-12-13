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
use File::Find ();

my $test = Plack::Test->create( grepcpan->to_app );
my $res  = $test->request( GET '/' );
ok $res->is_success, 'GET / is successful';

my $csp = $res->header('Content-Security-Policy-Report-Only');
ok defined $csp, 'GET / carries a CSP';
like $csp, qr/(?:^|; )script-src 'self' https:\/\/cdn\.jsdelivr\.net(?:;|$)/,
    'scripts come only from the site and the CDN';
unlike $csp, qr/script-src[^;]*'unsafe-inline'/,
    'inline script is not allowed';
like $csp, qr/object-src 'none'/,      'plugins are blocked';
like $csp, qr/frame-ancestors 'self'/, 'framing by other sites is blocked';

unlike $res->content, qr/<script(?![^>]*\ssrc=)[^>]*>/i,
    'the home page has no inline <script>';

# No template may need inline script: no <script> without src, no on* handler attribute.
my @templates;
File::Find::find( sub { push @templates, $File::Find::name if /\.tt\z/ },
    "$FindBin::Bin/../views" );
ok scalar @templates, 'found the templates';
for my $file ( sort @templates ) {
    open my $fh, '<', $file or die "open $file: $!";
    my $tt = do { local $/; <$fh> };
    close $fh;
    ( my $name = $file ) =~ s{.*/views/}{};
    unlike $tt, qr/<script(?![^>]*\ssrc=)[^>]*>/i,
        "$name: no inline <script>";
    unlike $tt, qr/\son[a-z]+\s*=/i, "$name: no on* handler attribute";
}

done_testing;
