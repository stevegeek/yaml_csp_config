# Changelog

## Unreleased

- Raise a clear error when the configuration file is empty or lacks the base key
- Report a missing group named by `CSP_CONFIGURATION_GROUP_KEY` as not found
- Only directives listed in `YamlLoader::DIRECTIVES` are accepted; any other name now raises the unsupported
  directive error (previously any public method of the policy was accepted)
- `rake yaml_csp_config:view` no longer fails on boolean directives such as `upgrade_insecure_requests`
- Document that environment variable additions are used literally (quote keywords such as `'self'`)
- Drop support for Ruby 3.2 (minimum is now Ruby 3.3)

## 1.3.0

- Add support for Ruby 4.0 and Rails 8.1
- Drop support for Rails 7.0 and 7.1 (minimum is now Rails 7.2)

## 1.2.0

- Support Rails 8

## 1.1.0

- Tweak to dependencies

## 1.0.3

- Update tests to check against Ruby 3 and Rails 7

## 1.0.2

- Fix generator

## 1.0.1

- Update gem description

## 1.0.0

- Initial release
