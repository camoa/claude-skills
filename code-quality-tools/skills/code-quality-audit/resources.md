# External Resources

Links to official documentation and learning resources.

## Official Documentation

### PHP Tools

- [PHPStan User Guide](https://phpstan.org/user-guide/getting-started)
- [PHPStan Rule Levels](https://phpstan.org/user-guide/rule-levels)
- [PHPMD Rules](https://phpmd.org/rules/)
- [PHPUnit Code Coverage](https://docs.phpunit.de/en/10.5/code-coverage.html)

### Drupal-Specific

- [phpstan-drupal](https://github.com/mglaman/phpstan-drupal)
- [phpstan-deprecation-rules](https://github.com/phpstan/phpstan-deprecation-rules) —
  what to use instead of `mglaman/drupal-check`, which declares
  `mglaman/phpstan-drupal ^1.0.0` and no direct `phpstan/phpstan`; PHPStan 1.x is what
  that resolves to
- [Drupal Coder](https://www.drupal.org/project/coder)
- [Drupal Testing Documentation](https://www.drupal.org/docs/develop/automated-testing)

### Coverage Tools

- [PCOV Documentation](https://github.com/krakjoe/pcov)
- [PCOV vs Xdebug Comparison](https://thephp.cc/articles/pcov-or-xdebug)
- [Codecov Setup](https://about.codecov.io/blog/measuring-php-code-coverage-with-phpunit-and-github-actions/)

## Learning Resources

### TDD

- [Oliver Davies: TDD in Drupal](https://www.oliverdavies.uk/blog/writing-new-drupal-8-module-using-test-driven-development-tdd)
- [Drupal Commerce: Test Types](https://drupalcommerce.org/blog/45322/commerce-2x-unit-kernel-and-functional-tests-oh-my)

### SOLID Principles

- [SOLID in Drupal](https://drupal.com.ua/152/mastering-oop-and-solid-principles-php-drupal-examples-complete-guide)
- [Matt Glaman: DI Anti-Patterns](https://mglaman.dev/blog/dependency-injection-anti-patterns-drupal)
- [Drupal Services and DI](https://www.drupal.org/docs/drupal-apis/services-and-dependency-injection)

### DRY Principle

- [Sandi Metz: The Wrong Abstraction](https://sandimetz.com/blog/2016/1/20/the-wrong-abstraction)
- [SensioLabs: DRY Balance](https://sensiolabs.com/blog/2025/the-dry-principle-finding-the-delicate-balance-between-code-reuse-and-clarity)
- [Drupalize.me: Traits in Drupal](https://drupalize.me/blog/peek-traits-drupal-8)

## Packages

### Required (Drupal)

Project scope — the analysers that resolve the project's own classes:

```bash
composer require --dev \
  "phpstan/phpstan:^1.12.4||^2.0" \
  phpstan/extension-installer:^1.4 \
  "mglaman/phpstan-drupal:^1.2.12||^2.1.2" \
  "phpstan/phpstan-deprecation-rules:^1.2||^2.0" \
  "drupal/coder:^8.3.30||^9.0"
```

Isolated scope — one bin namespace per tool, so their dependency trees never have to
agree with the site's:

```bash
composer require --dev bamarni/composer-bin-plugin:^1.9
composer config --json extra.bamarni-bin.forward-command true
composer bin phpmd require --dev phpmd/phpmd:^2.15
composer bin phpcpd require --dev systemsdk/phpcpd:^9.0
```

The constraints above are ranges because `drupal/core-dev` pins the same packages:
`drupal/coder ^8.3.x` on both supported majors, and `phpstan/phpstan ^1.12.4` on Drupal
10. A single-branch constraint fails to install rather than delivering a newer tool.
`schema/tool-catalog.json` carries the resolver run behind each range.

> **Note**: `mglaman/drupal-check` cannot be installed into a project this skill
> configures. Its 1.5.0 `composer.json` declares `mglaman/phpstan-drupal ^1.0.0` and
> `phpstan/phpstan-deprecation-rules ^1.0.0`, and declares no dependency on
> `phpstan/phpstan` at all. PHPStan 1.x arrives transitively, because phpstan-drupal 1.x
> requires `phpstan/phpstan ^1.12`. This skill installs the PHPStan 2.x stack, so the two
> cannot resolve together. Use `phpstan/phpstan-deprecation-rules` with
> `mglaman/phpstan-drupal` 2.x instead.
>
> Upstream state, checked 2026-08-28: not marked abandoned on Packagist, not archived on
> GitHub, latest release 1.5.0 (2024-08-14). The constraint above is the reason to reach
> for something else; the project's health is not.

#### Upgrading to phpstan-drupal 2.1.0

2.1.0 enables nine rules by default that were previously opt-in:
`testClassSuffixNameRule`, `dependencySerializationTraitPropertyRule`,
`accessResultConditionRule`, `cacheableDependencyRule`, `hookFormAlterRule`,
`loggerFromFactoryPropertyAssignmentRule`, `entityStorageDirectInjectionRule`,
`symfonyYamlParseRule`, `entityOperationsCacheabilityRule`.

Expect a step increase in findings on the first run after upgrading, on a codebase
that did not change. These are newly reported defects, not newly introduced ones.

**Breaking change for an existing config**: the `hookRules` parameter was renamed to
`hookFormAlterRule`. PHPStan rejects a configuration file that still uses the old key,
so this fails at startup. Rename it before upgrading.

Two further changes surface findings in untouched code: `ContainerInterface::has()` now
returns `bool` instead of being inferred always-true (restore with
`drupal: bleedingEdge: containerHasAlwaysTrue: true`), and a long-standing inverted type
check in the `LoadIncludes` rule was fixed, so its errors now fire on code using
concrete `ModuleHandler` classes.

To suppress one rule, disable that rule (`drupal: rules: <name>: false`). Do not add
`excludePaths` for `tests/`, `*.module` or `*.install` - those patterns make several of
the default rules structurally unable to fire. See `templates/drupal/phpstan.neon`.

### Optional

- [PHPMetrics](https://github.com/phpmetrics/PhpMetrics) - Visual reports
- [Psalm](https://psalm.dev/) - Alternative static analyzer
- [Rector](https://getrector.org/) - Automated refactoring

## CI/CD Services

- [Codecov](https://codecov.io/) - Coverage reporting
- [Coveralls](https://coveralls.io/) - Coverage reporting
- [SonarQube](https://www.sonarqube.org/) - All-in-one analysis
