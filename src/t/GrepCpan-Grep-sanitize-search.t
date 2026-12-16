use strict;
use warnings;
use utf8;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

my @tests = (
    [ qq{one\nline\n} => q{oneline} ],
    [
        q{somethïng diffêrènt with àccęnts} =>
            q{somethïng diffêrènt with àccęnts}
    ],
);

my @preserve = (
    undef,                          '',
    "Something to drink",           "with some 123456789 numbers",
    q{and now some quotes '"' <--}, q{some\tescaped\ttabs\t\t},
    q[.*:;{}&-?()<>()@$|=],         q{()},
    q{日本語テスト},                      q{café résumé naïve},
    qq{some\ttabs\t\t},             q{\(\{\d+(,\d+)?\}},
    q{\bOff\s*\(},                  q{a+b # c `d` €},
);

push @tests, map { [ $_, $_ ] } @preserve;

foreach my $t (@tests) {
    my ( $in, $out ) = @$t;
    is GrepCpan::Grep::_sanitize_search($in), $out,
        "_sanitize_search(" . ( $in // 'undef' ) . ")";
}

done_testing;
