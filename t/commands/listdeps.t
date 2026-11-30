use strict;
use warnings;
use Test::More 0.88;
use Test::Deep;

use Dist::Zilla::App::Tester;
use Dist::Zilla::App::Command::listdeps;
use Test::DZil;
use Test::Fatal;

# see also t/plugins/autoprereqs.t
my %prereqs = (
  requires => {
    # DZPA::Main should not be extracted
    'DZPA::Base::Moose1'    => 0,
    'DZPA::Base::Moose2'    => 0,
    'DZPA::Base::base1'     => 0,
    'DZPA::Base::base2'     => 0,
    'DZPA::Base::base3'     => 0,
    'DZPA::Base::parent1'   => 0,
    'DZPA::Base::parent2'   => 0,
    'DZPA::Base::parent3'   => 0,
    'DZPA::IgnoreAPI'       => 0,
    'DZPA::IndentedRequire' => '3.45',
    'DZPA::IndentedUse'     => '0.13',
    'DZPA::MinVerComment'   => '0.50',
    'DZPA::ModRequire'      => 0,
    'DZPA::NotInDist'       => 0,
    'DZPA::Role'            => 0,
    'DZPA::ScriptUse'       => 0,
    'base'                  => 0,
    'lib'                   => 0,
    'parent'                => 0,
    'perl'                  => 5.008,
    'strict'                => 0,
    'warnings'              => 0,
  },
  recommends => {
    'Term::ReadLine::Gnu'   => 0,
    'Archive::Tar::Wrapper' => 0.15
  },
  suggests   => {
    'PPI::XS'               => 1.23
  }
);

my %versions = ('String::Formatter' => 0);
for my $type (keys %prereqs) {
  @versions{ keys %{$prereqs{$type}} } = values %{$prereqs{$type}};
}

my @default_prereqs = (
  keys %{$prereqs{requires}},
  keys %{$prereqs{recommends}}
);

for my $how (
  [ [ ],                    sub {$_} ], # normal
  [ [ '--versions' ],       sub { "$_ = $versions{$_}" }   ],
  [ [ '--cpanm-versions' ], sub { "$_~$versions{$_}" } ],
) {
  my @opt  = @{ $how->[0] };
  my $map  = $how->[1];
  my $desc = @opt ? "@opt" : "default";

  my $make_bag = sub { bag(map {; $map->() } grep {; $_ ne 'perl' } @_) };

  subtest "$desc output" => sub {
    {
      my $output = test_dzil(
        'corpus/dist/AutoPrereqs',
        [ qw(listdeps), @opt ]
      )->output;

      cmp_deeply(
        [ split("\n", $output) ],
        $make_bag->(@default_prereqs),
        "all prereqs listed as output",
      );
    }

    {
      my $output = test_dzil(
        'corpus/dist/AutoPrereqs',
        [ qw(listdeps --no-requires), @opt ]
      )->output;

      cmp_deeply(
        [ split("\n", $output) ],
        $make_bag->(keys %{$prereqs{recommends}}),
        "no recommended prereqs listed as output, --no-requires",
      );
    }

    {
      my $output = test_dzil(
        'corpus/dist/AutoPrereqs',
        [ qw(listdeps --no-recommends), @opt ]
      )->output;

      cmp_deeply(
        [ split("\n", $output) ],
        $make_bag->(keys %{$prereqs{requires}}),
        'no recommended prereqs listed as output, --no-recommends',
      );
    }

    {
      my $output = test_dzil(
        'corpus/dist/AutoPrereqs',
        [ qw(listdeps --suggests), @opt ]
      )->output;

      cmp_deeply(
        [ split("\n", $output) ],
        $make_bag->(@default_prereqs, keys %{$prereqs{suggests}}),
        'no recommended prereqs listed as output, --suggests',
      );
    }

    foreach my $arg (qw(--author --develop)) {
      my $output = test_dzil(
        'corpus/dist/AutoPrereqs',
        [ 'listdeps', $arg, @opt ]
      )->output;

      cmp_deeply(
        [ split("\n", $output) ],
        $make_bag->('String::Formatter', @default_prereqs),
        'develop prereqs included in output for ' . $arg,
      );
    }
  };
}

{
  # A munger that adds code, and so a prerequisite that AutoPrereqs finds.
  package inc::AddsUse;
  use Moose;
  with 'Dist::Zilla::Role::FileMunger';

  sub munge_file {
    my ($self, $file) = @_;
    return unless $file->name eq 'lib/DZT/Sample.pm';
    $file->content("use DZPA::AddedByMunger;\n" . $file->content);
  }
}

{
  # A munger that declares that it cannot change the prerequisites, and that
  # cannot run until they are installed, as one that loads the modules cannot.
  package inc::NeedsPrereqs;
  use Moose;
  with 'Dist::Zilla::Role::PrereqNeutralMunger';

  sub munge_files { die "the prerequisites of the dist are not installed\n" }
}

subtest 'a munger that cannot change the prerequisites' => sub {
  my $tzil = Builder->from_config(
    { dist_root => 'corpus/dist/DZT' },
    {
      add_files => {
        'source/dist.ini' => simple_ini(
          qw(GatherDir AutoPrereqs =inc::AddsUse =inc::NeedsPrereqs)
        ),
      },
    },
  );

  my $prereqs;
  is(
    exception {
      $prereqs = Dist::Zilla::App::Command::listdeps->prereqs($tzil);
    },
    undef,
    'listdeps does not run its munge_files',
  );

  ok(
    $prereqs && exists $prereqs->as_string_hash->{runtime}{requires}{'DZPA::AddedByMunger'},
    'and still runs every other munger, before it reads the prerequisites',
  );

  like(
    exception { $tzil->build },
    qr/the prerequisites of the dist are not installed/,
    'a build still runs its munge_files',
  );
};

done_testing;
