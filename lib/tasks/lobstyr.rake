namespace :lobstyr do
  desc "Set up Lobstyr for first use"
  task setup: :environment do
    puts "Setting up Lobstyr..."

    # Run migrations
    puts "Running migrations..."
    Rake::Task["db:migrate"].invoke

    # Seed default agent
    puts "Seeding default agent..."
    Rake::Task["db:seed"].invoke

    # Generate password digest for production
    if ENV["LOBSTYR_PASSWORD"].present?
      digest = BCrypt::Password.create(ENV["LOBSTYR_PASSWORD"])
      puts "\nGenerated password digest (set as LOBSTYR_PASSWORD_DIGEST env var):"
      puts digest
    end

    puts "\nSetup complete! Start the server with: bin/dev"
    puts "Default login password: lobstyr (change via LOBSTYR_PASSWORD_DIGEST env var)"
  end

  desc "Generate a password digest for production"
  task :password, [ :password ] => :environment do |_, args|
    password = args[:password] || ENV["LOBSTYR_PASSWORD"]
    if password.blank?
      puts "Usage: bin/rails lobstyr:password[your_password]"
      puts "  or:  LOBSTYR_PASSWORD=your_password bin/rails lobstyr:password"
      exit 1
    end

    digest = BCrypt::Password.create(password)
    puts "Password digest:"
    puts digest
    puts "\nSet this as LOBSTYR_PASSWORD_DIGEST environment variable."
  end
end
