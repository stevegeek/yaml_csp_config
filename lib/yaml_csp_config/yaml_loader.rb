# frozen_string_literal: true

module YamlCspConfig
  # The entity that is responsible for loading the YAML and applying overrides
  class YamlLoader
    DIRECTIVES = %i[
      base_uri
      block_all_mixed_content
      child_src
      connect_src
      default_src
      font_src
      form_action
      frame_ancestors
      frame_src
      img_src
      manifest_src
      media_src
      navigate_to
      object_src
      plugin_types
      prefetch_src
      referrer
      report_to
      report_uri
      require_trusted_types_for
      sandbox
      script_src
      script_src_attr
      script_src_elem
      style_src
      style_src_attr
      style_src_elem
      trusted_types
      upgrade_insecure_requests
      worker_src
    ].freeze

    class << self
      def call(policy, config_file = YamlCspConfig.configuration.configuration_file_path)
        new(policy, config_file).configure
      end
    end

    def initialize(
      policy,
      config_file_path,
      group_key: YamlCspConfig.configuration.default_env_var_group_key,
      var_key_prefix: YamlCspConfig.configuration.default_env_var_additions_key_prefix
    )
      raise ArgumentError, "Config file doesn't exist" unless File.exist?(config_file_path)

      @policy = policy
      @config_file_path = config_file_path
      @env_var_group_key = group_key
      @env_var_key_prefix = var_key_prefix
    end

    def configure
      configure_with_overrides.each do |rule, values|
        unless DIRECTIVES.include?(rule.to_sym)
          raise StandardError, "A CSP configuration was defined for an unsupported directive/setting: #{rule}"
        end

        policy.send(rule, *values)
      end

      policy
    end

    private

    attr_reader :policy, :config_file_path, :env_var_group_key, :env_var_key_prefix

    def raw_configuration
      parsed = ERB.new(File.read(config_file_path.to_s)).result(binding)
      YAML.safe_load(parsed, permitted_classes: [Symbol], aliases: true)
    end

    def configure_with_overrides
      config = raw_configuration
      base = config.is_a?(Hash) ? config[config_key_base] : nil
      unless base.is_a?(Hash)
        raise StandardError, "No '#{config_key_base}' configuration found in #{config_file_path}"
      end
      policies = base.transform_values { |v| parse_policies_config(v) }
      env_var_direct_override(
        env_var_group_override(
          config,
          env_override(config, policies)
        )
      )
    end

    # Override with any Rails env specific config
    def env_override(config, policies)
      d = config[Rails.env.to_s]
      return policies unless d
      raise(StandardError, "The config is invalid for env #{Rails.env}") unless d.is_a?(Hash)
      d.each { |k, v| add_to_csp(policies, k, v) }
      policies
    end

    # Optional an overriding config group can be specified by name in an environment variable
    def env_var_group_override(config, policies)
      group_name = ENV[env_var_group_key]
      return policies if group_name.nil? || group_name.empty? || group_name == Rails.env
      d = config[group_name]
      raise(StandardError, "The config group #{group_name} was not found in #{config_file_path}") if d.nil?
      raise(StandardError, "The config is invalid for #{group_name}") unless d.is_a?(Hash)
      d.each { |k, v| add_to_csp(policies, k, v) }
      policies
    end

    # Allow environment variables to add to rules
    def env_var_direct_override(policies)
      DIRECTIVES.each do |rule|
        d = rule.to_s
        k = env_var_key_prefix + d.upcase
        override_env_var_value = ENV[k]
        add_to_csp(policies, d, override_env_var_value.split(" ")) if override_env_var_value
      end
      policies
    end

    def add_to_csp(policies, rule, value)
      policies[rule] ||= []
      policies[rule] += parse_policies_config(value)
    end

    def parse_policies_config(policy)
      Array.wrap(policy).flatten
    end

    def config_key_base
      @config_key_base ||= YamlCspConfig.configuration.yaml_config_base_key.to_s
    end
  end
end
