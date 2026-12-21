require 'spec_helper'
require 'bosh/template/renderer'

RSpec.describe 'LDAP configuration', template: true do
  let(:rendered_template) do
    compiled_template('rabbitmq-server', 'config-files/17-ldap.conf', manifest_properties)
  end
  let(:rendered_ca_cert) do
    compiled_template('rabbitmq-server', 'ldap-cacert.pem', manifest_properties)
  end
  let(:rendered_client_cert) do
    compiled_template('rabbitmq-server', 'ldap-cert.pem', manifest_properties)
  end
  let(:rendered_client_key) do
    compiled_template('rabbitmq-server', 'ldap-key.pem', manifest_properties)
  end

  context 'when LDAP is disabled' do
    let(:manifest_properties) do
      { 'rabbitmq-server' => { 'ldap' => { 'enabled' => false } } }
    end

    it 'renders an empty config file' do
      expect(rendered_template).to be_empty
      expect(rendered_ca_cert).to be_empty
      expect(rendered_client_cert).to be_empty
      expect(rendered_client_key).to be_empty
    end
  end

  context 'when LDAP is enabled' do
    let(:auth_backends) { ['internal', 'ldap'] }

    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'auth_backends' => auth_backends,
            'servers' => ['ldap.example.org', 'ldap-backup.example.org'],
            'port' => 636,
            'use_ssl' => true,
            'ssl' => {
              'cacert' => 'LDAP CA certificate',
              'verify' => true,
              'cert' => 'LDAP client certificate',
              'key' => 'LDAP client private key'
            },
            'user_dn_pattern' => 'cn=${username},ou=people,dc=example,dc=org',
            'bind_dn' => 'cn=search,dc=example,dc=org',
            'bind_password' => 'test-password',
            'user_base_dn' => 'ou=people,dc=example,dc=org',
            'user_search_attribute' => 'sAMAccountName'
          }
        }
      }
    end

    it 'renders the default authentication backend order' do
      expect(rendered_template).to include('auth_backends.1 = internal')
      expect(rendered_template).to include('auth_backends.2 = ldap')
      expect(rendered_template).to include('auth_ldap.servers.1 = ldap.example.org')
      expect(rendered_template).to include('auth_ldap.servers.2 = ldap-backup.example.org')
      expect(rendered_template).to include('auth_ldap.port = 636')
      expect(rendered_template).to include('auth_ldap.use_ssl = true')
      expect(rendered_template).to include('auth_ldap.ssl_options.verify = verify_peer')
      expect(rendered_template).to include('auth_ldap.ssl_options.cacertfile = /var/vcap/jobs/rabbitmq-server/etc/ldap-cacert.pem')
      expect(rendered_template).to include('auth_ldap.ssl_options.certfile = /var/vcap/jobs/rabbitmq-server/etc/ldap-cert.pem')
      expect(rendered_template).to include('auth_ldap.ssl_options.keyfile = /var/vcap/jobs/rabbitmq-server/etc/ldap-key.pem')
      expect(rendered_template).to include('auth_ldap.user_dn_pattern = cn=${username},ou=people,dc=example,dc=org')
      expect(rendered_template).to include('auth_ldap.dn_lookup_bind.user_dn = cn=search,dc=example,dc=org')
      expect(rendered_template).to include('auth_ldap.dn_lookup_bind.password = test-password')
      expect(rendered_template).to include('auth_ldap.dn_lookup_base = ou=people,dc=example,dc=org')
      expect(rendered_template).to include('auth_ldap.dn_lookup_attribute = sAMAccountName')
      expect(rendered_ca_cert).to eq("LDAP CA certificate\n")
      expect(rendered_client_cert).to eq("LDAP client certificate\n")
      expect(rendered_client_key).to eq("LDAP client private key\n")
    end

    context 'when the backend order is configured' do
      let(:auth_backends) { ['ldap', 'internal'] }

      it 'renders the backends in the configured order' do
        expect(rendered_template).to include('auth_backends.1 = ldap')
        expect(rendered_template).to include('auth_backends.2 = internal')
      end
    end
  end

  context 'when LDAP bind credentials are incomplete' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org'],
            'bind_dn' => 'cn=search,dc=example,dc=org'
          }
        }
      }
    end

    it 'fails with a clear error' do
      expect { rendered_template }.to raise_error(
        'Both rabbitmq-server.ldap.bind_dn and rabbitmq-server.ldap.bind_password must be configured together'
      )
    end
  end

  context 'when the LDAP user lookup settings are incomplete' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org'],
            'user_base_dn' => 'ou=people,dc=example,dc=org'
          }
        }
      }
    end

    it 'fails with a clear error' do
      expect { rendered_template }.to raise_error(
        'Both rabbitmq-server.ldap.user_base_dn and rabbitmq-server.ldap.user_search_attribute must be configured together'
      )
    end
  end

  context 'when the configured authentication backends are invalid' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org'],
            'auth_backends' => ['ldap', 'ldap']
          }
        }
      }
    end

  end

  context 'when LDAP TLS peer verification is disabled' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org'],
            'use_ssl' => true,
            'ssl' => {
              'cacert' => 'LDAP CA certificate',
              'verify' => false
            }
          }
        }
      }
    end

  end

  context 'when LDAP is enabled without servers' do
    let(:manifest_properties) do
      { 'rabbitmq-server' => { 'ldap' => { 'enabled' => true } } }
    end

    it 'fails with a clear error' do
      expect { rendered_template }.to raise_error(
        'At least one LDAP server must be configured when rabbitmq-server.ldap.enabled is true'
      )
    end
  end

  context 'when SSL and StartTLS are both enabled' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org'],
            'use_ssl' => true
          }
        }
      }
    end

  end


  context 'when OAuth is also enabled' do
    let(:manifest_properties) do
      {
        'rabbitmq-server' => {
          'oauth' => { 'enabled' => true },
          'ldap' => {
            'enabled' => true,
            'servers' => ['ldap.example.org']
          }
        }
      }
    end

    it 'fails because both configure authentication backends' do
      expect { rendered_template }.to raise_error(
        'RabbitMQ OAuth and LDAP cannot both be enabled because they configure conflicting authentication backends'
      )
    end
  end
end
