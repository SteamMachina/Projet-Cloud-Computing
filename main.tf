# Azure Provider source and version being used
terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "=4.1.0"
    }
  }
}

# Configure the Microsoft Azure Provider
provider "azurerm" {
  features {}
  subscription_id = var.subscription_id
}

# Create a resource group
resource "azurerm_resource_group" "example" {
  name     = var.resource_group_name
  location = var.location
}

# Create a virtual network within the resource group
resource "azurerm_virtual_network" "example" {
  name                = "example-network"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  address_space       = ["10.0.0.0/16"]
}

resource "azurerm_public_ip" "example" {
  name                = "acceptanceTestPublicIp1"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
  allocation_method   = "Static"

  tags = {
    environment = "Production"
  }
}

resource "azurerm_ssh_public_key" "example" {
  name                = "public_key"
  resource_group_name = azurerm_resource_group.example.name
  location            = var.location
  public_key          = file("/home/lily/.ssh/id_rsa.pub")
}

resource "azurerm_subnet" "internal" {
  name                 = "internal"
  resource_group_name  = azurerm_resource_group.example.name
  virtual_network_name = azurerm_virtual_network.example.name
  address_prefixes     = ["10.0.2.0/24"]
}

resource "azurerm_network_interface" "main" {
  name                = "network_interface"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  ip_configuration {
    name                          = "testconfiguration1"
    subnet_id                     = azurerm_subnet.internal.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.example.id  # Ajouter
  }
}

resource "azurerm_linux_virtual_machine" "main" {
  name                            = "virtual_machine"
  computer_name                   = "flaskvm"
  location                        = azurerm_resource_group.example.location
  resource_group_name             = azurerm_resource_group.example.name
  network_interface_ids           = [azurerm_network_interface.main.id]
  size                            = var.vm_size
  admin_username                  = var.admin_username
  admin_password                  = var.admin_password
  disable_password_authentication = false

  source_image_reference {
    publisher = "Canonical"
    offer     = "0001-com-ubuntu-server-jammy"
    sku       = "22_04-lts"
    version   = "latest"
  }

  os_disk {
    name                 = "myosdisk1"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }

  tags = {
    environment = "staging"
  }

  custom_data = base64encode(<<-CLOUDINIT
    #cloud-config
    packages:
      - python3-pip
    write_files:
      - path: /home/testadmin/app.py
        content: |
          from flask import Flask, request, jsonify
          from azure.storage.blob import BlobServiceClient, generate_blob_sas, BlobSasPermissions
          from datetime import datetime, timedelta, timezone
          import os

          app = Flask(__name__)

          CONN_STR  = os.environ["AZURE_STORAGE_CONNECTION_STRING"]
          CONTAINER = os.environ.get("AZURE_CONTAINER_NAME", "content")
          client           = BlobServiceClient.from_connection_string(CONN_STR)
          container_client = client.get_container_client(CONTAINER)

          @app.route("/files", methods=["GET"])
          def list_files():
              blobs = [b.name for b in container_client.list_blobs()]
              return jsonify(blobs)

          @app.route("/files/<name>", methods=["GET"])
          def read_file(name):
              data = container_client.get_blob_client(name).download_blob().readall()
              return data, 200

          @app.route("/files/<name>", methods=["POST"])
          def write_file(name):
              container_client.upload_blob(name, request.data, overwrite=True)
              return jsonify({"status": "uploaded", "name": name})

          @app.route("/files/<name>/sas", methods=["GET"])
          def get_sas(name):
              sas = generate_blob_sas(
                  account_name=client.account_name,
                  container_name=CONTAINER,
                  blob_name=name,
                  account_key=client.credential.account_key,
                  permission=BlobSasPermissions(read=True),
                  expiry=datetime.now(timezone.utc) + timedelta(hours=1),
              )
              url = f"https://{client.account_name}.blob.core.windows.net/{CONTAINER}/{name}?{sas}"
              return jsonify({"sas_url": url})

          if __name__ == "__main__":
              app.run(host="0.0.0.0", port=5000)
      - path: /etc/systemd/system/flask.service
        content: |
          [Unit]
          Description=Flask App
          After=network.target
          [Service]
          Environment="AZURE_STORAGE_CONNECTION_STRING=${azurerm_storage_account.example.primary_connection_string}"
          Environment="AZURE_CONTAINER_NAME=content"
          ExecStart=/usr/bin/python3 /home/testadmin/app.py
          Restart=always
          User=testadmin
          [Install]
          WantedBy=multi-user.target
    runcmd:
      - pip3 install flask azure-storage-blob
      - systemctl daemon-reload
      - systemctl enable flask
      - systemctl start flask
  CLOUDINIT
  )
}

resource "azurerm_storage_account" "example" {
  name                     = var.storage_account_name
  resource_group_name      = azurerm_resource_group.example.name
  location                 = azurerm_resource_group.example.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
}

resource "azurerm_storage_container" "example" {
  name                  = var.container_name
  storage_account_name  = azurerm_storage_account.example.name
  container_access_type = "private"
}

resource "azurerm_storage_blob" "example" {
  name                   = "my-awesome-content.zip"
  storage_account_name   = azurerm_storage_account.example.name
  storage_container_name = azurerm_storage_container.example.name
  type                   = "Block"
  source_content         = "placeholder content"
}

resource "azurerm_network_security_group" "example" {
  name                = "flask-nsg"
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  security_rule {
    name                       = "allow-flask"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "5000"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "allow-ssh"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_interface_security_group_association" "example" {
  network_interface_id      = azurerm_network_interface.main.id
  network_security_group_id = azurerm_network_security_group.example.id
}