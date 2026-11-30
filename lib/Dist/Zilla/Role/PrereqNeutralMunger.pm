package Dist::Zilla::Role::PrereqNeutralMunger;
# ABSTRACT: a file munger whose changes cannot affect the prerequisites

use Moose::Role;
with 'Dist::Zilla::Role::FileMunger';

use Dist::Zilla::Pragmas;

use namespace::autoclean;

=head1 DESCRIPTION

A FileMunger plugin takes this role to declare that nothing that it does to
the files can change the prerequisites of the distribution.  A plugin that
changes only POD is the usual case: the
L<PrereqScanner|Dist::Zilla::Role::PrereqScanner> plugins read the code, and
POD is not code.

C<dzil listdeps> runs the build only up to the
L<PrereqSource|Dist::Zilla::Role::PrereqSource> plugins, and then it discards
the files.  It calls C<munge_files> on every other FileMunger, because a munger
can change the code that a prerequisite scanner reads.  It does not call
C<munge_files> on a plugin with this role.  So such a plugin can do work that
needs the prerequisites of the distribution to be installed, such as loading
its modules, and C<dzil listdeps --missing> can still name those
prerequisites before they are installed.

A full build calls C<munge_files> on every FileMunger, with this role or
without it.

=cut

1;
