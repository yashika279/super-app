# Staff accounts are managed from the terminal; there is no sign-up page.
#
#   bin/rails staff:create NAME="Asha Rao" EMAIL=asha@example.com
#   bin/rails staff:reset_password EMAIL=asha@example.com
#   bin/rails staff:reset_two_factor EMAIL=asha@example.com
#   bin/rails staff:list
#
# Passwords are typed at a hidden prompt, never passed as arguments.
namespace :staff do
  def staff_env!(name)
    ENV.fetch(name) { abort "Set #{name}=..., e.g. bin/rails staff:create NAME=\"Asha Rao\" EMAIL=asha@example.com" }
  end

  def staff_find!(email)
    User.find_by(email_address: email.strip.downcase) || abort("No staff account for #{email}")
  end

  def staff_ask_password
    require "io/console"
    $stdout.sync = true # show prompts before any error message
    read = lambda do |prompt|
      $stdout.print prompt
      line = $stdin.tty? ? $stdin.noecho(&:gets) : $stdin.gets
      $stdout.puts
      line.to_s.chomp
    end

    password = read.call("Password (at least #{User::MIN_PASSWORD_LENGTH} characters): ")
    abort "Passwords did not match" unless password == read.call("Repeat password: ")
    password
  end

  # Activity log entry; these tasks run in a terminal, so nobody is signed in.
  def staff_audit!(action, user)
    AuditEvent.record!(action, user: nil, actor_name: "Terminal (#{ENV.fetch("USER", "unknown")})", subject: user.email_address)
  end

  def staff_save!(user)
    return if user.save

    abort user.errors.full_messages.to_sentence
  end

  desc "Create a staff account (NAME, EMAIL); they set up two-factor sign-in at first login"
  task create: :environment do
    user = User.new(name: staff_env!("NAME"), email_address: staff_env!("EMAIL"))
    user.password = staff_ask_password
    staff_save!(user)
    staff_audit!("staff.created", user)
    puts "Created #{user.email_address}. They will set up two-factor sign-in when they first sign in."
  end

  desc "Set a new password for a staff account (EMAIL) and sign them out everywhere"
  task reset_password: :environment do
    user = staff_find!(staff_env!("EMAIL"))
    user.password = staff_ask_password
    staff_save!(user)
    user.sessions.destroy_all
    staff_audit!("staff.password_reset", user)
    puts "Password changed for #{user.email_address}; their sessions were signed out."
  end

  desc "Turn off two-factor for a staff account (EMAIL) who lost their phone; they set it up again at next sign-in"
  task reset_two_factor: :environment do
    user = staff_find!(staff_env!("EMAIL"))
    user.reset_two_factor!
    staff_audit!("staff.two_factor_reset", user)
    puts "Two-factor reset for #{user.email_address}; their sessions were signed out."
  end

  desc "List staff accounts"
  task list: :environment do
    User.order(:email_address).each do |user|
      two_factor = user.two_factor_enabled? ? "2FA on" : "2FA not set up"
      puts format("%-35s %-25s %s", user.email_address, user.name, two_factor)
    end
  end
end
