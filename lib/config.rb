require 'json'
require 'digest'
module OracleVM
  def self.hostname(config)
    name = "#{config.fetch('organisationCode')}-#{config.fetch('vmName')}".downcase.tr('_', '-')
    raise 'Invalid derived hostname: use at most 63 characters, ending in a letter or digit' unless name.match?(/\A[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\z/)
    name
  end
  def self.load_config(root)
    manifest = JSON.parse(File.read(File.join(root, 'manifest.json')))
    config = JSON.parse(File.read(File.join(root, 'vm-config.json')))
    raise 'Unsupported schema' unless manifest.fetch('schemaVersion') == 1 && config.fetch('schemaVersion') == 1
    raise 'Release mismatch' unless config.fetch('provisioning').fetch('release') == manifest.fetch('release')
    %w[organisationCode systemCode databaseCode vmName].each do |key|
      raise "Invalid #{key}" unless config.fetch(key).is_a?(String) && config[key].match?(/\A[A-Za-z0-9][A-Za-z0-9_-]{0,39}\z/)
    end
    hostname(config)
    resources = config.fetch('resources')
    {'memoryMB'=>4096..65536,'cpus'=>2..32}.each do |key, range|
      raise "Invalid #{key}" unless resources.fetch(key).is_a?(Integer) && range.cover?(resources[key])
    end
    network = config.fetch('network')
    defaults = manifest.fetch('defaults')
    %w[httpPort httpEnabled].each do |key|
      network[key] = defaults.fetch(key) unless network.key?(key)
    end
    raise 'Invalid httpEnabled: expected boolean' unless [true, false].include?(network.fetch('httpEnabled'))
    raise 'HTTP support is deferred: network.httpEnabled must be false (HTTPS only)' if network.fetch('httpEnabled')
    %w[sshPort databasePort httpsPort httpPort].each do |key|
      port = network[key]
      raise "Invalid #{key}: expected integer 1024..65535" unless port.is_a?(Integer) && (1024..65535).cover?(port)
    end
    ports = network.values_at('sshPort', 'databasePort', 'httpsPort')
    ports << network.fetch('httpPort') if network.fetch('httpEnabled')
    raise 'Duplicate enabled host ports' unless ports.uniq.size == ports.size
    raise 'Unsupported database service' unless config.fetch('database').fetch('serviceName') == 'FREEPDB1'
    auth = config.fetch('authentication', {})
    raise 'Invalid authentication object' unless auth.is_a?(Hash)
    key = auth.fetch('ownerPublicKey', '')
    raise 'Invalid ownerPublicKey: use a single Ed25519 public key without options' unless key.is_a?(String) && (key.empty? || (key.bytesize <= 1024 && key.match?(/\Assh-ed25519 [A-Za-z0-9+\/]+={0,2}( [A-Za-z0-9_.@-]+)?\z/)))
    downloads = File.expand_path(config.fetch('downloadsPath'), root)
    raise 'Downloads directory missing' unless File.directory?(downloads)
    [manifest, config, downloads]
  end
  def self.verify_media(manifest, downloads)
    manifest.fetch('media').each do |asset|
      path = File.join(downloads, asset.fetch('path'))
      raise "Missing media: #{path}" unless File.file?(path)
      raise "SHA256 mismatch: #{path}" unless Digest::SHA256.file(path).hexdigest == asset.fetch('sha256')
      puts "Verified #{asset.fetch('name')}"
    end
  end
end
