#!/bin/bash

echo "instance successfully initialized"

if systemctl status --quiet docker; then 
	sudo apt update 
	sudo apt install -y docker.io
	systemctl enable --now docker 
fi 

