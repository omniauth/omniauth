require 'omniauth/key_store'

module OmniAuth
  # The AuthHash is a normalized schema returned by all OmniAuth
  # strategies. It maps as much user information as the provider
  # is able to provide into the InfoHash (stored as the `'info'`
  # key).
  class AuthHash < OmniAuth::KeyStore
    def self.subkey_class
      Hashie::Mash
    end

    # Tells you if this is considered to be a valid
    # OmniAuth AuthHash. The requirements for that
    # are that it has a provider name, a uid, and a
    # valid info hash. See InfoHash#valid? for
    # more details there.
    def valid?
      info = info()
      present?(uid) && present?(provider) && !info.nil? && info.valid?
    end

    def regular_writer(key, value)
      value = to_info_hash(value) if key.eql?('info') && value.is_a?(Hash) && !value.is_a?(InfoHash)
      super
    end

    class InfoHash < OmniAuth::KeyStore
      def self.subkey_class
        Hashie::Mash
      end

      # Providers sometimes send empty or whitespace-only strings for
      # fields they do not have; those count as missing here, so the
      # fallback chain still reaches a usable value.
      def name
        return fetch(:name) if present?(self[:name])

        full_name = [first_name, last_name].select { |part| present?(part) }.join(' ')
        return full_name unless full_name.empty?
        return nickname if present?(nickname)

        email if present?(email)
      end

      def name?
        !!name
      end
      alias valid? name?

      # slice, except, select, and reject return a subset of the info,
      # which shouldn't gain a calculated name when converted with #to_hash.
      def slice(*keys)
        subset(super)
      end

      def except(*keys)
        subset(super)
      end

      def select
        subset(super)
      end

      def reject
        subset(super)
      end

      def to_hash
        hash = super
        hash['name'] = name if !instance_variable_defined?(:@subset) && !present?(hash['name']) && name
        hash
      end

    private

      def present?(value)
        !value.nil? && value != false && !(value.is_a?(String) && value.strip.empty?)
      end

      # Only whether @subset is defined matters, not its value.
      def subset(info)
        info.instance_variable_set(:@subset, nil)
        info
      end
    end

  private

    def present?(value)
      !value.nil? && value != false && !(value.is_a?(String) && value.strip.empty?)
    end

    # Hashie hands the writer an AuthHash it has just copied, so its entries
    # can move into the InfoHash as they are. Copying it again with
    # InfoHash.new would repeat that work at every nested info key, which
    # takes quadratic time. Any other hash may belong to the caller, so it
    # is still copied.
    def to_info_hash(value)
      return InfoHash.new(value) unless value.is_a?(AuthHash)

      info = InfoHash.new
      value.each_pair { |k, v| info.regular_writer(k, v) }
      info
    end
  end
end
