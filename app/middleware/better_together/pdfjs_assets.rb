# frozen_string_literal: true

module BetterTogether
  # Serves the vendored PDF.js viewer used by the PDF reader block. The files find each other by relative path,
  # so they cannot go through the asset pipeline and its digested names.
  class PdfjsAssets
    VERSION = '6.5.438'
    PREFIX = "/bt-pdfjs/#{VERSION}".freeze
    VIEWER_PATH = "#{PREFIX}/web/viewer.html".freeze

    # The policy PDF.js ships in viewer.html, plus who may frame it. The app's own policy would block its wasm.
    CONTENT_SECURITY_POLICY = [
      "default-src 'none'", "script-src 'self' 'wasm-unsafe-eval'", "worker-src 'self' blob:", "style-src 'self'",
      "img-src 'self' blob: data:", 'media-src blob:', "font-src 'self' data:", "connect-src 'self' blob: data:",
      "base-uri 'none'", "form-action 'none'", "frame-ancestors 'self'"
    ].join('; ').freeze

    HEADERS = {
      'cache-control' => 'public, max-age=31536000, immutable',
      'content-security-policy' => CONTENT_SECURITY_POLICY,
      'x-content-type-options' => 'nosniff',
      'x-frame-options' => 'SAMEORIGIN'
    }.freeze

    def initialize(app, root: BetterTogether::Engine.root.join('lib/better_together/pdfjs', VERSION).to_s)
      @app = app
      @files = Rack::Files.new(root)
    end

    def call(env)
      path = env['PATH_INFO']
      return @app.call(env) unless path.start_with?("#{PREFIX}/") && %w[GET HEAD].include?(env['REQUEST_METHOD'])

      status, headers, body = @files.call(env.merge('PATH_INFO' => path.delete_prefix(PREFIX), 'SCRIPT_NAME' => ''))
      headers.merge!(HEADERS) if status < 300
      [status, headers, body]
    end
  end
end
