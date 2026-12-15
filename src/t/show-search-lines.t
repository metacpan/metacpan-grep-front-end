use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use FindBin qw($Bin);
use Template;

# Render show-search.tt with one code block: each line gets its own number from start_at,
# only the matched lines get is-match, and the code is escaped.
my $tt = Template->new(
    INCLUDE_PATH => "$Bin/../views",
    START_TAG    => quotemeta('<%'),
    END_TAG      => quotemeta('%>'),
    ANYCASE      => 1,
) or die Template->error;

my $code = join "\n", 'my $x = 1;', 'print "<script>alert(1)</script>";',
    'exit;';

my $out = '';
$tt->process(
    'show-search.tt',
    {
        search => 'script',
        qft    => '',
        qd     => '',
        qci    => '',
        qifl   => '',
        query  => {
            results => [
                {
                    distro  => 'Foo-Bar',
                    version => '1.0',
                    files   => ['lib/Foo.pm'],
                    matches => [
                        {
                            file   => 'lib/Foo.pm',
                            blocks => [
                                {
                                    start_at   => 10,
                                    matchlines => [11],
                                    code       => $code
                                }
                            ],
                        },
                    ],
                },
            ],
        },
    },
    \$out,
) or die $tt->error;

my @lines = $out =~ m{(<code class="gc-code__line[^"]*" data-n="\d+">)}g;
is scalar @lines, 3, 'one code element per line';

my %class_of = map { /data-n="(\d+)"/ ? ( $1 => $_ ) : () } @lines;
is [ sort keys %class_of ], [ 10, 11, 12 ],
    'lines are numbered from start_at';

like $class_of{11}, qr/\bis-match\b/, 'the matched line is marked';
unlike $class_of{$_}, qr/\bis-match\b/, "line $_ is not marked" for 10, 12;

unlike $out, qr/<script>/,       'the code is not emitted raw';
like $out,   qr/&lt;script&gt;/, 'the code is escaped';
like $out,   qr/#L11"/, 'the metacpan link points at the first match';

done_testing;
