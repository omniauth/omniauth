require 'helper'

describe OmniAuth::Builder do
  let(:recorder) do
    Class.new do
      attr_reader :app, :args, :opts, :block

      def initialize(app, *args, **opts, &block)
        @app = app
        @args = args
        @opts = opts
        @block = block
      end
    end
  end

  describe '#provider' do
    it 'uses the strategy with the arguments, merged options and block' do
      klass = recorder
      inner = ->(_env) {}
      prok = proc {}
      middleware = OmniAuth::Builder.new do
        options :foo => 'bar', :baz => 'tik'
        provider klass, 'key', 'secret', :baz => 'tok', &prok
        run inner
      end.to_app

      expect(middleware).to be_instance_of(klass)
      expect(middleware.app).to equal(inner)
      expect(middleware.args).to eq(%w[key secret])
      expect(middleware.opts).to eq(:foo => 'bar', :baz => 'tok')
      expect(middleware.block).to equal(prok)
    end

    it 'merges the options into a hash given as the last argument' do
      klass = Class.new do
        include OmniAuth::Strategy

        args :key
      end
      settings = Class.new(Hash)[:baz => 'tok']
      middleware = OmniAuth::Builder.new do
        options :foo => 'bar', :baz => 'tik'
        provider klass, 'key', settings
        run ->(_env) {}
      end.to_app

      expect(middleware.options).to include('key' => 'key', 'foo' => 'bar', 'baz' => 'tok')
    end

    it 'leaves a last argument alone when it is not a hash or keyword arguments follow it' do
      klass = recorder
      middleware = OmniAuth::Builder.new do
        options :foo => 'bar'
        provider klass, 'key'
        provider klass, {:key => 'secret'}, :baz => 'tok'
        run ->(_env) {}
      end.to_app

      expect(middleware).to have_attributes(:args => ['key'], :opts => {:foo => 'bar'})
      expect(middleware.app).to have_attributes(:args => [{:key => 'secret'}], :opts => {:foo => 'bar', :baz => 'tok'})
    end

    it 'uses the strategy named by a symbol or string' do
      stub_const('OmniAuth::Strategies::MyStrategy', recorder)
      inner = ->(_env) {}
      builder = OmniAuth::Builder.new(inner)
      builder.provider :my_strategy
      builder.provider 'my_strategy', :foo => 'bar'
      middleware = builder.to_app

      expect(middleware).to be_instance_of(recorder)
      expect(middleware.opts).to eq({})
      expect(middleware.app).to be_instance_of(recorder)
      expect(middleware.app.opts).to eq(:foo => 'bar')
      expect(middleware.app.app).to equal(inner)
    end

    it 'translates a symbol to a constant' do
      expect(OmniAuth::Strategies).to receive(:const_get).with('MyStrategy', false).and_return(Class.new)
      OmniAuth::Builder.new(nil) do
        provider :my_strategy
      end
    end

    it 'accepts a class' do
      class ExampleClass; end

      expect do
        OmniAuth::Builder.new(nil) do
          provider ExampleClass
        end
      end.not_to raise_error
    end

    it "raises a helpful LoadError message if it can't find the class" do
      expect do
        OmniAuth::Builder.new(nil) do
          provider :lorax
        end
      end.to raise_error(LoadError, 'Could not find matching strategy for :lorax. You may need to install an additional gem (such as omniauth-lorax).')
    end

    it "doesn't translate a symbol to a top-level constant" do
      class MyStrategy; end

      expect do
        OmniAuth::Builder.new(nil) do
          provider :my_strategy
        end
      end.to raise_error(LoadError, 'Could not find matching strategy for :my_strategy. You may need to install an additional gem (such as omniauth-my_strategy).')
    end
  end

  describe '#options' do
    it 'defaults to an empty hash' do
      expect(OmniAuth::Builder.new(nil).options).to eq({})
    end

    it 'falls back to an empty hash after being set to nil' do
      builder = OmniAuth::Builder.new(nil)
      builder.options nil

      expect(builder.options).to eq({})
    end

    it 'merges provided options in' do
      k = Class.new
      b = OmniAuth::Builder.new(nil)
      expect(b).to receive(:use).with(k, :foo => 'bar', :baz => 'tik')

      b.options :foo => 'bar'
      b.provider k, :baz => 'tik'
    end

    it 'adds an argument if no options are provided' do
      k = Class.new
      b = OmniAuth::Builder.new(nil)
      expect(b).to receive(:use).with(k, :foo => 'bar')

      b.options :foo => 'bar'
      b.provider k
    end
  end

  describe '#on_failure' do
    it 'passes the block to the config' do
      prok = proc {}

      with_config_reset(:on_failure) do
        OmniAuth::Builder.new(nil).on_failure(&prok)

        expect(OmniAuth.config.on_failure).to eq(prok)
      end
    end
  end

  describe '#before_options_phase' do
    it 'passes the block to the config' do
      prok = proc {}

      with_config_reset(:before_options_phase) do
        OmniAuth::Builder.new(nil).before_options_phase(&prok)

        expect(OmniAuth.config.before_options_phase).to eq(prok)
      end
    end
  end

  describe '#before_request_phase' do
    it 'passes the block to the config' do
      prok = proc {}

      with_config_reset(:before_request_phase) do
        OmniAuth::Builder.new(nil).before_request_phase(&prok)

        expect(OmniAuth.config.before_request_phase).to eq(prok)
      end
    end
  end

  describe '#after_request_phase' do
    it 'passes the block to the config' do
      prok = proc {}

      with_config_reset(:after_request_phase) do
        OmniAuth::Builder.new(nil).after_request_phase(&prok)

        expect(OmniAuth.config.after_request_phase).to eq(prok)
      end
    end
  end

  describe '#before_callback_phase' do
    it 'passes the block to the config' do
      prok = proc {}

      with_config_reset(:before_callback_phase) do
        OmniAuth::Builder.new(nil).before_callback_phase(&prok)

        expect(OmniAuth.config.before_callback_phase).to eq(prok)
      end
    end
  end

  describe '#configure' do
    it 'passes the block to the config' do
      prok = proc {}
      allow(OmniAuth).to receive(:configure).and_call_original

      OmniAuth::Builder.new(nil).configure(&prok)

      expect(OmniAuth).to have_received(:configure) do |&block|
        expect(block).to eq(prok)
      end
    end
  end

  describe '#call' do
    it 'passes env to to_app.call' do
      app = lambda { |env| [200, {}, env['CUSTOM_ENV_VALUE']] }
      builder = OmniAuth::Builder.new(app)
      env = {'REQUEST_METHOD' => 'GET', 'PATH_INFO' => '/some/path', 'CUSTOM_ENV_VALUE' => 'VALUE'}

      expect(builder.call(env)).to eq([200, {}, 'VALUE'])
    end

    it 'builds the middleware stack once and reuses it' do
      built = 0
      middleware = Class.new do
        define_method(:initialize) do |app, *_args, **_opts|
          built += 1
          @app = app
        end

        def call(env)
          @app.call(env)
        end
      end
      builder = OmniAuth::Builder.new(lambda { |_env| [200, {}, ['ok']] })
      builder.provider middleware
      env = {'REQUEST_METHOD' => 'GET', 'PATH_INFO' => '/'}

      expect([builder.call(env), builder.call(env)]).to eq([[200, {}, ['ok']]] * 2)
      expect(built).to eq(1)
    end
  end

  def with_config_reset(option)
    old_config = OmniAuth.config.send(option)
    yield
    OmniAuth.config.send("#{option}=", old_config)
  end
end
