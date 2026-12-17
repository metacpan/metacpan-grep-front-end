use v5.36;

use Test2::V0;
use Test2::Plugin::NoWarnings;

use GrepCpan::Zoekt;

# GrepCpan::Zoekt::query turns a git grep -l run into a zoekt query

my $fixed = q{--fixed-string};

is GrepCpan::Zoekt::query( 'use strict', $fixed, 0, ['distros/'] ),
    'type:file case:yes (file:"^distros(?:/|$)") content:"use strict"',
    'a fixed string search of every distro';

is GrepCpan::Zoekt::query( 'Foo', $fixed, 1, ['distros/'] ),
    'type:file case:yes (file:"^distros(?:/|$)") content:"(?i)Foo"',
    'case insensitive in the content only, the paths stay case sensitive';

is GrepCpan::Zoekt::query( q{say "hi"}, $fixed, 0, ['distros/'] ),
    'type:file case:yes (file:"^distros(?:/|$)") content:"say \\"hi\\""',
    'a double quote is escaped for the query';

is GrepCpan::Zoekt::query( 'a::b', $fixed, 0,
    [ 'distros/F/Foo-Bar/*', ':!/*/t/*', ':!*.md' ] ),
    'type:file case:yes (file:"^distros/F/Foo-Bar/.*$")'
    . ' -file:"^.*/t/.*$" -file:"^.*\\\\.md$" content:"a::b"',
    'a distro, the excludes and a regex dot';

is GrepCpan::Zoekt::query( 'new', $fixed, 0,
    [ 'distros/*.pm', 'distros/*.pl' ] ),
    'type:file case:yes (file:"^distros/.*\\\\.pm$" or file:"^distros/.*\\\\.pl$")'
    . ' content:"new"',
    'two filetypes are one include each';

is GrepCpan::Zoekt::query( 'process_\w+', '-P', 0, ['distros/'] ), undef,
    'a PCRE search goes to git grep';
is GrepCpan::Zoekt::query( 'ab', $fixed, 0, ['distros/'] ), undef,
    'two characters have no trigram, git grep lists them';
ok GrepCpan::Zoekt::query( "\xc3\xa9t\xc3\xa9", $fixed, 0, ['distros/'] ),
    'three characters in five UTF-8 bytes use zoekt';
ok GrepCpan::Zoekt::query( "D\xc3\x89J\xc3\x80", $fixed, 0, ['distros/'] ),
    'a non-ASCII search uses zoekt';
is GrepCpan::Zoekt::query( "D\xc3\x89J\xc3\x80", $fixed, 1, ['distros/'] ),
    undef,
    'a case insensitive non-ASCII search goes to git grep';

# zoekt also folds k to U+212A and s to U+017F; git folds ASCII only
foreach my $text ( 'kelvin', 'SWEET', 'use strict' ) {
    is GrepCpan::Zoekt::query( $text, $fixed, 1, ['distros/'] ), undef,
        "'$text' case insensitive: git grep lists it";
    ok GrepCpan::Zoekt::query( $text, $fixed, 0, ['distros/'] ),
        "'$text' case sensitive uses zoekt";
}

# zoekt indexes a skipped file as 'NOT-INDEXED: contains binary content' etc.
foreach
    my $text ( 'contains', 'binary content', 'few trigrams', 'size limit' )
{
    is GrepCpan::Zoekt::query( $text, $fixed, 0, ['distros/'] ), undef,
        "'$text' could match a skipped file: git grep lists it";
}
is GrepCpan::Zoekt::query( 'BINARY', $fixed, 1, ['distros/'] ), undef,
    '  case insensitive too';
ok GrepCpan::Zoekt::query( 'BINARY', $fixed, 0, ['distros/'] ),
    '  a case sensitive search that cannot match uses zoekt';
is GrepCpan::Zoekt::query( 'use', $fixed, 0, [':!*.md'] ), undef,
    'no include pathspec goes to git grep';

# git pathspecs: '*' and '?' cross '/', no wildcard is a path or a directory
my @cases = (
    [ 'distros/',            'distros/A/B/x.pm',    1 ],
    [ 'distros/',            'distrosX/x.pm',       0 ],
    [ 'distros/*.pm',        'distros/A/B/x.pm',    1 ],
    [ 'distros/*.pm',        'distros/A/B/x.pmx',   0 ],
    [ 'distros/?/B/*',       'distros/A/B/x.pm',    1 ],
    [ 'distros/[AB]/*',      'distros/C/B/x.pm',    0 ],
    [ ':!/*/t/*',            'distros/A/B/t/x.t',   1 ],
    [ ':!/*/t/*',            'distros/A/B/lib/x',   0 ],
    [ ':!/*README',          'distros/A/B/README',  1 ],
    [ ':!/*README',          'distros/A/B/READMEx', 0 ],
    [ 'distros/A/a+b(c).pm', 'distros/A/a+b(c).pm', 1 ],
);
foreach my $case (@cases) {
    my ( $spec, $path, $match ) = @$case;
    my ( undef, $regex ) = GrepCpan::Zoekt::pathspec_regex($spec);
    is( ( $path =~ $regex ) ? 1 : 0, $match, "$spec on $path" );
}

is [ GrepCpan::Zoekt::pathspec_regex(':!*.md') ], [ 1, '^.*\\.md$' ],
    'an exclude';

done_testing;
