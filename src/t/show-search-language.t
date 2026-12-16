use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use FindBin qw($Bin);
use Template;

# Each file's code lines carry the Prism language of its extension, Perl by default.
my $tt = Template->new(
    INCLUDE_PATH => "$Bin/../views",
    START_TAG    => quotemeta('<%'),
    END_TAG      => quotemeta('%>'),
    ANYCASE      => 1,
) or die Template->error;

my %expected = (
    'lib/Foo.pm'   => 'perl',
    'Foo.xs'       => 'c',
    'ppport.h'     => 'c',
    'META.json'    => 'json',
    'META.YML'     => 'yaml',
    'share/app.js' => 'javascript',
    'bin/setup.sh' => 'bash',
    'Makefile'     => 'perl',
);

my $out = '';
$tt->process(
    'show-search.tt',
    {
        search => 'x',
        qft    => '',
        qd     => '',
        qci    => '',
        qifl   => '',
        query  => {
            results => [
                {
                    distro  => 'Foo-Bar',
                    version => '1.0',
                    files   => [ sort keys %expected ],
                    matches => [
                        map {
                            {
                                file   => $_,
                                blocks => [
                                    {
                                        start_at   => 1,
                                        matchlines => [1],
                                        code       => 'x'
                                    }
                                ],
                            }
                        } sort keys %expected
                    ],
                },
            ],
        },
    },
    \$out,
) or die $tt->error;

my @langs = $out =~ m{<code class="gc-code__line language-(\w+)}g;
is \@langs, [ map { $expected{$_} } sort keys %expected ],
    'every file gets the language of its extension';

done_testing;
