# Azure Medallion Lakehouse — one-command deploy / demo / validate / destroy.
.PHONY: help setup deploy demo validate destroy

TF := terraform -chdir=terraform
IP := $(shell curl -s https://api.ipify.org)

help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
	  awk 'BEGIN{FS=":.*?## "}{printf "  \033[36m%-12s\033[0m %s\n", $$1, $$2}'

setup: ## Create the local venv with the pytds driver
	bash scripts/setup.sh

deploy: ## terraform init + apply (opens the Synapse firewall to your current IP)
	$(TF) init
	$(TF) apply -auto-approve -var client_ip=$(IP)

demo: ## Land bronze CSV, build silver/gold via CETAS, query gold
	bash scripts/demo.sh

validate: ## Independently verify the lake state
	bash scripts/validate.sh

destroy: ## Tear everything down
	$(TF) destroy -auto-approve -var client_ip=$(IP)
