# Bootstrap 5.3 still uses Sass @import and global functions; hide those
# third-party deprecation warnings so our own build output stays readable.
Rails.application.config.dartsass.build_options << "--quiet-deps" << "--silence-deprecation=import"
