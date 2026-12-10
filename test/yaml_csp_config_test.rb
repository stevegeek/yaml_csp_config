# frozen_string_literal: true

require "test_helper"
require "tempfile"

module YamlCspConfig
  class Test < ActiveSupport::TestCase
    SELF_POLICY = "'self'"
    DATA_PROTOCOL_POLICY = "data:"

    teardown do
      ENV.delete("CSP_CONFIGURATION_ADDITIONS_SCRIPT_SRC")
      ENV.delete("CSP_CONFIGURATION_GROUP_KEY")
      Rails.env = "test"
    end

    test "loads from default location" do
      YamlCspConfig.configure
      policy = ActionDispatch::ContentSecurityPolicy.new.load_from_yml
      assert_kind_of ActionDispatch::ContentSecurityPolicy, policy
      assert_includes policy.directives, "script-src"
      assert_equal [SELF_POLICY, "https://www.google-analytics.com"], policy.directives["script-src"]
      assert_equal [SELF_POLICY, DATA_PROTOCOL_POLICY], policy.directives["font-src"]
      assert_equal [SELF_POLICY, DATA_PROTOCOL_POLICY, "https://www.google-analytics.com", "foobar"],
        policy.directives["img-src"]
    end

    test "loads Rails env configuration" do
      Rails.env = "development"
      YamlCspConfig.configure
      policy = ActionDispatch::ContentSecurityPolicy.new.load_from_yml
      assert_kind_of ActionDispatch::ContentSecurityPolicy, policy
      assert_includes policy.directives, "script-src"
      assert_equal [SELF_POLICY, "https://www.google-analytics.com", "'unsafe-eval'", "https://localhost:3035"],
        policy.directives["script-src"]
      assert_equal [SELF_POLICY, DATA_PROTOCOL_POLICY], policy.directives["font-src"]
    end

    test "allow additions by environment variable" do
      ENV["CSP_CONFIGURATION_ADDITIONS_SCRIPT_SRC"] = "test"
      YamlCspConfig.configure
      policy = ActionDispatch::ContentSecurityPolicy.new.load_from_yml
      assert_kind_of ActionDispatch::ContentSecurityPolicy, policy
      assert_includes policy.directives, "script-src"
      assert_equal [SELF_POLICY, "https://www.google-analytics.com", "test"], policy.directives["script-src"]
    end

    test "allow additions by environment specified group" do
      ENV["CSP_CONFIGURATION_GROUP_KEY"] = "demo_app"
      YamlCspConfig.configure
      policy = ActionDispatch::ContentSecurityPolicy.new.load_from_yml
      assert_kind_of ActionDispatch::ContentSecurityPolicy, policy
      assert_includes policy.directives, "script-src"
      assert_equal [SELF_POLICY, "https://www.google-analytics.com", "https://cdnjs.cloudflare.com"],
        policy.directives["script-src"]
    end

    test "raises when the base key is missing" do
      error = assert_raises(StandardError) { load_yaml("other_key:\n  script_src: :self\n") }
      assert_includes error.message, "content_security_policy"
      assert_includes error.message, @path
    end

    test "raises when the file is empty" do
      error = assert_raises(StandardError) { load_yaml("") }
      assert_includes error.message, "content_security_policy"
      assert_includes error.message, @path
    end

    test "raises when the environment specified group is not found" do
      ENV["CSP_CONFIGURATION_GROUP_KEY"] = "missing_group"
      error = assert_raises(StandardError) { load_yaml("content_security_policy:\n  script_src: :self\n") }
      assert_includes error.message, "missing_group"
      assert_includes error.message, "not found"
    end

    test "raises when the environment specified group is not a hash" do
      ENV["CSP_CONFIGURATION_GROUP_KEY"] = "bad_group"
      error = assert_raises(StandardError) do
        load_yaml("content_security_policy:\n  script_src: :self\nbad_group: invalid\n")
      end
      assert_equal "The config is invalid for bad_group", error.message
    end

    test "raises for a policy method that is not a supported directive" do
      error = assert_raises(StandardError) { load_yaml("content_security_policy:\n  build: :self\n") }
      assert_includes error.message, "unsupported directive/setting: build"
    end

    test "evaluates ERB in the YAML" do
      policy = load_yaml("content_security_policy:\n  script_src:\n    - <%= 'https://erb.example' %>\n")
      assert_equal ["https://erb.example"], policy.directives["script-src"]
    end

    test "loads from a custom file path" do
      policy = load_yaml("content_security_policy:\n  default_src: https://custom.example\n")
      assert_equal ["https://custom.example"], policy.directives["default-src"]
    end

    test "supports boolean directives" do
      policy = load_yaml("content_security_policy:\n  upgrade_insecure_requests: true\n")
      assert_equal true, policy.directives["upgrade-insecure-requests"]
      assert_includes policy.build, "upgrade-insecure-requests"
    end

    private

    def load_yaml(content)
      Tempfile.create(["csp", ".yml"]) do |file|
        file.write(content)
        file.flush
        @path = file.path
        YamlCspConfig::YamlLoader.call(ActionDispatch::ContentSecurityPolicy.new, file.path)
      end
    end
  end
end
