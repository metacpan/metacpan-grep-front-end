# metacpan-grep-front-end

Grep Front End code for [grep.metacpan.org](https://grep.metacpan.org)

[![Build Status](https://travis-ci.org/metacpan/metacpan-grep-front-end.svg?branch=master)](https://travis-ci.org/metacpan/metacpan-grep-front-end)
[![Coverage Status](https://coveralls.io/repos/github/metacpan/metacpan-grep-front-end/badge.svg?branch=master&cache=1)](https://coveralls.io/github/metacpan/metacpan-grep-front-end?branch=master)

[![grep.metacpan](https://raw.githubusercontent.com/metacpan/metacpan-grep-front-end/master/public/static/images/grep-cpan-logo-flat.png)](https://grep.metacpan.org)

## Getting started

Requirements: `git`, `make`, and Docker with Docker Compose.

Run the site on your machine with one command:

	> git clone https://github.com/metacpan/metacpan-grep-front-end.git
	> cd metacpan-grep-front-end
	> make
	...
	HTTP::Server::PSGI: Accepting connections at http://0:3000/

Then open http://127.0.0.1:5010.

`make` does two things:

1. It clones [metacpan-cpan-extracted-lite](https://github.com/metacpan/metacpan-cpan-extracted-lite)
   next to this repository (`../metacpan-cpan-extracted-lite`), if it is not there yet.
   Production searches one large git repository of all of CPAN (about 20 GB, see the
   [source code](https://grep.metacpan.org/source-code) page); this small extract is enough
   to develop.
2. It builds and starts the `development` container (`make up`). The server reloads when a
   file in `src/lib` or `src/bin` changes. Stop it with `Ctrl-C`.

To contribute, fork the repository on GitHub, push a branch to your fork and open a pull request.

## Custom configurations

Each environment comes with its own environment,
by default they all use values from the default configuration `config.yml`,
but they can overwrite some values or provide some custom values using their own
file.

	config.yml
	environments/development.yml
	environments/metacpan.yml
	environments/production.yml

If you need two tweak your development environment you should look at `environments/development.yml`
You can even create your own environment if required.

From there you should be ready to

	# hack, hack, hack...
	-> Submit a Pull Request to GitHub
	# continue to hack, hack, ...
	have fun !
