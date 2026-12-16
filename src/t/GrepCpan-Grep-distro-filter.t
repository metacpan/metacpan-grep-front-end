use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Tools::Explain;
use Test2::Plugin::NoWarnings;

# Test the distro filter sanitization and validation logic
# extracted from GrepCpan::Grep::_get_match_cache

# This mirrors the distro validation logic in _get_match_cache
sub _normalize_distro {
    my ($search_distro) = @_;

    return undef unless defined $search_distro && length($search_distro);

    $search_distro =~ s{::+}{-}g;
    $search_distro =~ s{^\^}{};
    $search_distro =~ s{\.\*}{*}g;

    return undef unless length($search_distro);

    if ( $search_distro =~ qr{^([0-9a-zA-Z_\*\.])[0-9a-zA-Z_\*\.\-]*$} ) {
        return $search_distro;
    }

    return undef;    # invalid pattern
}

# Valid distro patterns
my @valid = (
    [ 'Mojo'      => 'Mojo',     'simple distro name' ],
    [ 'Mojo*'     => 'Mojo*',    'distro with trailing glob' ],
    [ 'Mojo.*'    => 'Mojo*',    'dot-star read as the glob star' ],
    [ '^Mojo.*'   => 'Mojo*',    'distro with leading caret stripped' ],
    [ '^App-*'    => 'App-*',    'caret + distro with dash and glob' ],
    [ 'App-Foo'   => 'App-Foo',  'distro with dash' ],
    [ 'Try-Tiny'  => 'Try-Tiny', 'typical distro name' ],
    [ 'Mojo::Foo' => 'Mojo-Foo', 'double-colon converted to dash' ],
    [ '*.pm'      => '*.pm',     'glob starting with star' ],
);

for my $t (@valid) {
    my ( $input, $expected, $desc ) = @$t;
    is _normalize_distro($input), $expected, "valid: $desc ($input => $expected)";
}

# Invalid distro patterns (should return undef)
my @invalid = (
    [ undef,      'undef input' ],
    [ '',         'empty string' ],
    [ '^',        'only a caret' ],
    [ '-Foo',     'leading dash' ],
    [ 'Foo;Bar',  'semicolon not allowed' ],
    [ 'Foo/Bar',  'slash not allowed' ],
    [ '../etc',   'path traversal attempt' ],
);

for my $t (@invalid) {
    my ( $input, $desc ) = @$t;
    is _normalize_distro($input), undef, "invalid: $desc";
}

# get_list_of_files_to_search reads the distro filter as a glob, never as
# a raw regex: '::', a leading '^', '*' and '.*' keep their meaning and
# every other character is literal.

use GrepCpan::Grep;

{
    my $grep = GrepCpan::Grep->new( distros_per_page => 20 );

    my $cache = {
        distros => {
            map { $_ => { prefix => "distros/x/$_", files => ['lib/X.pm'] } }
                qw{App-Foo App-Bar Try-Tiny Foo.Bar FooxBar My-App-Foo}
        },
    };

    my $distros_for = sub {
        my ($filter) = @_;
        my $files = $grep->get_list_of_files_to_search( $cache, 'test', 0,
            $filter, undef, undef );
        return [ sort map { m{^distros/x/([^/]+)/} ? $1 : $_ } @$files ];
    };

    is $distros_for->('App'), [qw{App-Bar App-Foo My-App-Foo}],
        'plain text is a substring match';
    is $distros_for->('^App-.*'), [qw{App-Bar App-Foo}],
        'leading caret anchors, .* matches anything';
    is $distros_for->('^App-*'), [qw{App-Bar App-Foo}], '* matches anything';
    is $distros_for->('try::tiny'), ['Try-Tiny'],
        ':: reads as a dash, case is ignored';
    is $distros_for->('Foo.Bar'),       ['Foo.Bar'], 'a dot is literal';
    is $distros_for->('App-(Foo|Bar)'), [],          'alternation is literal';

    for my $meta ( '(', '[', '{', '\\', '+', '?', '|', '$', '(a+)+$' ) {
        ok lives { $distros_for->($meta) },
            "distro filter '$meta' does not die";
    }
}

done_testing;
