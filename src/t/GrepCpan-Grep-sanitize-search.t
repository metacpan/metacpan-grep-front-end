use strict;
use warnings;
use utf8;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

# line breaks are removed, as a browser does for a single-line input;
# a NUL byte is removed, since it would cut the argument given to git
my @tests = (
    [ qq{foo\nbar}     => q{foobar} ],
    [ qq{foo\r\nbar\n} => q{foobar} ],
    [ qq{Mo\0ose}      => q{Moose} ],
);

my @preserve = (
    undef,                          '',
    "Something to drink",           "with some 123456789 numbers",
    q{and now some quotes '"' <--}, q{some\tescaped\ttabs\t\t},
    q[.*:;{}&-?()<>()@$|=],         q{()},
    q{日本語テスト},                      q{café résumé naïve},
    q{a+b},                         q{\d+\s+\w+},
    q{^#!/usr/bin/perl},            q{`uname -a`},
    qq{some\ttabs\t\t},             q{it's},
);

push @tests, map { [ $_, $_ ] } @preserve;

foreach my $t (@tests) {
    my ( $in, $out ) = @$t;
    is GrepCpan::Grep::_sanitize_search($in), $out,
        "_sanitize_search(" . ( $in // 'undef' ) . ")";
}

done_testing;
