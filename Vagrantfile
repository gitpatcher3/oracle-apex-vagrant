require_relative 'lib/config'
require 'base64'
manifest, settings, downloads = OracleVM.load_config(__dir__)
Vagrant.configure('2') do |config|
  box = manifest.fetch('box')
  config.vm.box = box.fetch('name')
  config.vm.box_url = box.fetch('url')
  config.vm.box_version = box.fetch('version')
  config.vm.provider 'virtualbox' do |vb|
    vb.name = "#{settings.fetch('organisationCode')}-#{settings.fetch('vmName')}"
    vb.memory = settings.fetch('resources').fetch('memoryMB')
    vb.cpus = settings.fetch('resources').fetch('cpus')
  end
  config.vm.synced_folder '.', '/vagrant', disabled: true
  config.vm.synced_folder downloads, '/downloads', mount_options: ['ro'], SharedFoldersEnableSymlinksCreate: false
  network = settings.fetch('network')
  # Fixed host SSH endpoint; guest port remains 22.
  config.vm.network 'forwarded_port', guest: 22, host: network.fetch('sshPort'),
    host_ip: '127.0.0.1', protocol: 'tcp', auto_correct: false, id: 'ssh'
  # Application endpoints are fixed per VM.
  mappings = [[1521, 'databasePort', 'oracle-database'], [8443, 'httpsPort', 'ords-https']]
  mappings << [8080, 'httpPort', 'ords-http'] if network.fetch('httpEnabled')
  mappings.each do |guest, key, id|
    config.vm.network 'forwarded_port', guest: guest, host: network.fetch(key),
      host_ip: '127.0.0.1', protocol: 'tcp', auto_correct: false, id: id
  end
  hashes = manifest.fetch('media').map { |asset| "#{asset.fetch('sha256')}  #{asset.fetch('path')}\n" }.join
  config.vm.provision 'os', type: 'shell', path: 'scripts/01-prepare-os.sh', privileged: true, args: [hashes, OracleVM.hostname(settings)]
  db = manifest.fetch('database')
  config.vm.provision 'authentication', type: 'shell', path: 'scripts/07-configure-authentication.sh', privileged: true,
    args: ['key:' + Base64.strict_encode64(settings.fetch('authentication', {}).fetch('ownerPublicKey', '')), ENV.fetch('GP3_INITIALISE_UNIX_PASSWORD', 'false')],
    env: { 'GP3_UNIX_PASSWORD' => ENV.fetch('GP3_UNIX_PASSWORD', '') }, sensitive: true
  media = manifest.fetch('media').find { |asset| asset.fetch('name') == 'database' }
  files = %w[oracle-free-start.sh oracle-free-stop.sh oracle-free-ready.sh oracle-free-26ai.service oracle-env.sh]
  payload = files.map { |name| Base64.strict_encode64(File.binread(File.join(__dir__, 'templates/database', name))) }
  config.vm.provision 'database', type: 'shell', path: 'scripts/02-install-database.sh', privileged: true,
    args: [media.fetch('path'), media.fetch('sha256'), db.fetch('rpm'), db.fetch('vendorConfigureSha256'), *payload],
    env: { 'GP3_DB_PASSWORD' => ENV.fetch('GP3_DB_PASSWORD', '') }, sensitive: true
  sqlcl = manifest.fetch('media').find { |asset| asset.fetch('name') == 'sqlcl' }
  ords = manifest.fetch('media').find { |asset| asset.fetch('name') == 'ords' }
  config.vm.provision 'sqlcl', type: 'shell', path: 'scripts/03-install-sqlcl.sh', privileged: true,
    args: [sqlcl.fetch('path'), sqlcl.fetch('sha256'), sqlcl.fetch('version')]
  config.vm.provision 'ords', type: 'shell', path: 'scripts/04-install-ords.sh', privileged: true,
    args: [ords.fetch('path'), ords.fetch('sha256'), ords.fetch('version')],
    env: { 'GP3_DB_PASSWORD' => ENV.fetch('GP3_DB_PASSWORD', ''), 'GP3_ORDS_PASSWORD' => ENV.fetch('GP3_ORDS_PASSWORD', '') }, sensitive: true

  apex = manifest.fetch('media').find { |asset| asset.fetch('name') == 'apex' }
  config.vm.provision 'apex', type: 'shell', path: 'scripts/05-install-apex.sh', privileged: true,
    args: [apex.fetch('path'), apex.fetch('sha256'), apex.fetch('version')],
    env: %w[GP3_APEX_PUBLIC_PASSWORD GP3_APEX_REST_PASSWORD GP3_APEX_ADMIN_PASSWORD].to_h { |name| [name, ENV.fetch(name, '')] }, sensitive: true
  service_unit = Base64.strict_encode64(File.binread(File.join(__dir__, 'templates/ords/ords.service')))
  config.vm.provision 'services', type: 'shell', path: 'scripts/06-configure-services.sh', privileged: true,
    args: [network.fetch('httpEnabled').to_s, service_unit]
  config.vm.provision 'os-smoke', type: 'shell', path: 'scripts/Test-OS.sh', privileged: true, args: ['key:' + Base64.strict_encode64(settings.fetch('authentication', {}).fetch('ownerPublicKey', '')), OracleVM.hostname(settings)], run: 'never'
  config.vm.provision 'database-smoke', type: 'shell', path: 'scripts/Test-Database.sh', privileged: true,
    args: [db.fetch('rpm')], run: 'never'
  config.vm.provision 'sqlcl-smoke', type: 'shell', path: 'scripts/Test-Sqlcl.sh', privileged: true,
    args: [sqlcl.fetch('version')], run: 'never'
  config.vm.provision 'services-smoke', type: 'shell', path: 'scripts/Test-Services.sh', privileged: true,
    args: [network.fetch('httpEnabled').to_s], run: 'never'
  config.vm.provision 'apex-smoke', type: 'shell', path: 'scripts/Test-Apex.sh', privileged: true, run: 'never'

  config.vm.provision 'ords-smoke', type: 'shell', path: 'scripts/Test-Ords.sh', privileged: true, args: [ords.fetch('version')], run: 'never'

end
