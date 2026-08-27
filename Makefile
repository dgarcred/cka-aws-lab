PROFILE    := default
REGION     := eu-north-1
ACCOUNT_ID := $(shell AWS_PROFILE=$(PROFILE) aws sts get-caller-identity --region $(REGION) --query Account --output text)
OWNER      := dgarcred
BUCKET     := $(OWNER)-terraform-state-$(ACCOUNT_ID)-$(REGION)-an
ENV        ?= dev
TF_DIR     := terraform/environments/$(ENV)

export AWS_PROFILE := $(PROFILE)

aws-sso-login:
	aws sso login --profile $(PROFILE)

init:
	terraform -chdir=$(TF_DIR) init \
	  -backend-config="bucket=$(BUCKET)" \
	  -backend-config="backend.hcl"

validate:
	terraform -chdir=$(TF_DIR) validate

plan:
	terraform -chdir=$(TF_DIR) plan -var-file=$(ENV).tfvars

apply:
	terraform -chdir=$(TF_DIR) apply -var-file=$(ENV).tfvars -auto-approve

destroy:
	terraform -chdir=$(TF_DIR) destroy -var-file=$(ENV).tfvars

fmt:
	terraform -chdir=$(TF_DIR) fmt -recursive

output:
	terraform -chdir=$(TF_DIR) output

stop:
	aws ec2 stop-instances \
	  --region $(REGION) \
	  --instance-ids $(shell terraform -chdir=$(TF_DIR) output -json instance_ids | jq -r '.[]')

start:
	aws ec2 start-instances \
	  --region $(REGION) \
	  --instance-ids $(shell terraform -chdir=$(TF_DIR) output -json instance_ids | jq -r '.[]')
