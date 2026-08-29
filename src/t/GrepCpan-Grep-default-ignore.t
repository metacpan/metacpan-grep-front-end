use strict;
use warnings;

use Test2::Bundle::Extended;
use Test2::Plugin::NoWarnings;

use GrepCpan::Grep;

# Server-side default ignore-list resolution: API and no-JS users should be
# able to opt into the same "common exclude rules" the browser applies.

my $DEFAULT = "*.PL, /t/*, *.md, .git*";

my $config = {
    'binaries'            => { 'git' => '/usr/bin/git' },
    'cache'               => { 'directory' => '/tmp/grep-test-default-ignore', 'version' => '0.01' },
    'gitrepo'             => '/metacpan-cpan-extracted',
    'maxworkers'          => '1',
    'nocache'             => '1',
    'default_ignore_files' => $DEFAULT,
    'limit'               => {
        'distros_per_page'      => '30',
        'files_git_run_bg'      => '2000',
        'files_per_search'      => '60',
        'search_context'        => '5',
        'search_context_distro' => '10',
        'search_context_file'   => '60'
    },
    'timeout' => { 'grep_search' => '900', 'user_search' => '18' },
};

my $grep = GrepCpan::Grep->new( config => $config );

# --- default_ignore_files accessor ---

is $grep->default_ignore_files, $DEFAULT, 'default_ignore_files reads config';

{
    my $no_default = GrepCpan::Grep->new( config => { %$config, default_ignore_files => undef } );
    is $no_default->default_ignore_files, '', 'missing config default yields empty string';
}

# --- _effective_ignore_files resolution ---

# opted in, nothing explicit -> server default
is $grep->_effective_ignore_files( undef, 1 ), $DEFAULT,
    'opt-in with undef qifl falls back to server default';
is $grep->_effective_ignore_files( '', 1 ), $DEFAULT,
    'opt-in with empty qifl falls back to server default';

# opted in, explicit non-empty list -> explicit list wins
is $grep->_effective_ignore_files( '*.bak', 1 ), '*.bak',
    'explicit list wins over default even when opted in';

# not opted in -> whatever was passed, no default injected
is $grep->_effective_ignore_files( undef, 0 ), undef,
    'no opt-in with undef stays undef (no filtering)';
is $grep->_effective_ignore_files( '', 0 ), '',
    'no opt-in with empty stays empty (no filtering)';
is $grep->_effective_ignore_files( '*.bak', 0 ), '*.bak',
    'no opt-in with explicit list is respected';

# default arg for $use_default is off
is $grep->_effective_ignore_files( undef ), undef,
    'use_default defaults to off';

done_testing;
