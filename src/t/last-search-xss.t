use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use FindBin qw($Bin);
use Template;

# Render _last_search.tt with a malicious "recent search" and confirm the
# stored payload is HTML-escaped in the text node, the title attribute, and
# the href query string. Before the fix, `search.display` was emitted raw in
# the text node and `search.query_string` raw in the href, allowing a stored
# XSS from a crafted (or legacy) recent-searches cookie entry.

# Mirror Dancer2's template_toolkit engine config (config.yml): custom
# <% %> tags and ANYCASE so lowercase `in`/`foreach` keywords parse.
my $tt = Template->new(
    INCLUDE_PATH => "$Bin/../views",
    START_TAG    => quotemeta('<%'),
    END_TAG      => quotemeta('%>'),
    ANYCASE      => 1,
) or die Template->error;

my $payload = '<script>alert("xss")</script>';

my $out = '';
$tt->process(
    'main/_last_search.tt',
    {
        last_searches => [
            {
                # legacy-style unescaped query string containing a quote break-out
                query_string => 'q="><script>alert(1)</script>',
                display      => $payload,
            },
        ],
    },
    \$out,
) or die $tt->error;

ok length $out, "template rendered output";

unlike $out, qr/<script>alert\("xss"\)<\/script>/,
    "raw <script> payload from display is not emitted verbatim";

like $out, qr/&lt;script&gt;/,
    "display payload is HTML-entity escaped in the output";

unlike $out, qr/href="\/search\?q="><script>/,
    "href query string cannot break out of the attribute";

# The payload from the security report: short enough to survive the
# 20-character truncation, so escaping has to happen after truncate.
my $short = '';
$tt->process(
    'main/_last_search.tt',
    {
        last_searches => [
            {
                query_string => 'q=%3Csvg%20onload%3Dalert%28%29%3E',
                display      => '<svg onload=alert()>',
            },
        ],
    },
    \$short,
) or die $tt->error;

unlike $short, qr/<svg/, "short event-handler payload is not emitted as a tag";

like $short, qr/&lt;svg onload=alert/,
    "short payload is escaped after truncation";

done_testing;
