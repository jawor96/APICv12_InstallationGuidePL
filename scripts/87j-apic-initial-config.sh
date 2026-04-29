#!/bin/bash
source ./scripts/00-cp4i-functions.sh

############################################################
# Help                                                     #
############################################################
Help()
{
	# Display Help
	PrintLn "This script requires the following utilities installed in your workstation:" "MAGENTA"
	PrintLn "   oc" "YELLOW"
    PrintLn "   yq" "YELLOW"
    PrintLn "   apic" "YELLOW"
	PrintLn "Syntax: 07f-apic-initial-config.sh [-h|n|i|k]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide APIC Namespace value." "CYAN"
	PrintLn "   i     Provide APIC Instance name." "CYAN"
	PrintLn "   k     Provide APIC Admin password." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "API Connect instance initial configuration." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################

INST_NAME="apim-demo"
NS_NAME="tools"
# APIC Local Variables
MAILSVR_HOST='mailpit-smtp.mailpit.svc.cluster.local'
MAILSVR_PORT=1025
ADMINUSER_EMAIL='admin@cp4i.demo.net'
APIC_REALM='admin/default-idp-1'
APIC_ADMIN_USER='admin'
APIC_ADMIN_PWD=''
APIC_ADMIN_ORG='admin'
APIC_MAILSERVER_NAME='mailpit-server'
#APIC_MAILSERVER_NAME='dummy-mail-server'
APIC_MAILSERVER_TITLE='Mail Pit Server'
#APIC_MAILSERVER_TITLE='Dummy Mail Server'
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

APIC_MGMT_INST_NAME='management'
API_TOKEN=''

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:k:h"
# Get the options
while getopts ${OPTSTRING} option; do
	case $option in
		h) # Display Help
			Help
			exit;;
		n) # Update namespace value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			NS_NAME=$OPTARG;;
		i) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			APIC_MGMT_INST_NAME=$OPTARG;;
		k) # Update ent key value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			APIC_ADMIN_PWD=$OPTARG;;
		:) # 
			PrintLn "ERROR: Option -$OPTARG requires an argument." "RED"
			Help
			exit 1;;
	  	?) # Invalid option
			PrintLn "ERROR: Invalid option: -$OPTARG" "RED"
			Help
			exit 1;;
    	*) #
      		PrintLn "ERROR: This should not happen." "RED"
			Help
      		exit 1;;
	esac
done

PrintLn "Checking pre-requisites..." "BLUE"
ValidateJQ
ValidateOC
#ValidateOpDeployed "datapower"
ValidateOpDeployed "apiconnect"
ValidateNS "$NS_NAME" "NOKEY"
#ValidateInstance "$INST_NAME" "APIConnectCluster" "$NS_NAME"
ValidateInstance "$APIC_MGMT_INST_NAME" "ManagementCluster" "$NS_NAME"

# Validate MailPit Deployment
if [ -z "$(oc get deployment mailpit -n mailpit --no-headers --ignore-not-found)" ]; then
	PrintLn "ERROR: Mail Server (MailPit) is not installed in namespace mailpit. Check and try again." "RED"
	exit 1
else
	if [ "$(oc get deployment mailpit -n mailpit -o jsonpath='{.status.conditions[0].status}')" != "True" ]; then
		PrintLn "ERROR: Mail Server (MailPit) in namespace mailpit is not ready. Check and try again." "RED"
		exit 1
	else
		PrintLn "INFO: Mail Server (MailPit) in namespace mailpit is ready." "YELLOW"
	fi
fi

#ValidateAPICcli "$INST_NAME" "$NS_NAME"
PressEnter

PrintLn "Getting APIC access info." "BLUE"
APIC_MGMT_SERVER_URL="https://"$(oc get route "${APIC_MGMT_INST_NAME}-platform-api" -n $NS_NAME -o jsonpath="{.spec.host}" --ignore-not-found)
if [ -z "$APIC_ADMIN_PWD" ]; then
	APIC_ADMIN_PWD=$(oc get secret "${APIC_MGMT_INST_NAME}-admin-secret" -n $NS_NAME -o jsonpath="{.data.password}" --ignore-not-found | base64 -d)
fi
oc get secret "${APIC_MGMT_INST_NAME}-cli-cred" -n $NS_NAME -o jsonpath="{.data.credential\\.json}" | base64 -d > credential.json
CLIENT_ID=$(jq -r '.id' credential.json)
CLIENT_SECRET=$(jq -r '.secret' credential.json)
rm -f credential.json
( echo "cat <<EOF" ; cat templates/template-apic-login.json ;) | \
	CLIENT_ID=${CLIENT_ID} \
	CLIENT_SECRET=${CLIENT_SECRET} \
	APIC_ADMIN_PWD=${APIC_ADMIN_PWD} \
	APIC_REALM=${APIC_REALM} \
	APIC_ADMIN_USER=${APIC_ADMIN_USER} \
	sh > apic-login.json
#################
# LOGIN TO APIC #
#################
PrintLn "Login to APIC with CMC Admin User..." "BLUE"
RESP_CODE=$(curl -X POST -s -k \
	--dump-header apic-api-header \
	-H 'Accept: application/json' \
	-H 'Content-Type: application/json' \
	--data @apic-login.json \
	--output apic-response-data.json \
	--write-out '%{response_code}' \
	$APIC_MGMT_SERVER_URL/api/token)
if [[ "${RESP_CODE}" != "200" ]]
then
	if [[ "${RESP_CODE}" == "401" ]]
	then
		PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
	else
		PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
		PrintLn "Check API Manager is up and running and properly configured." "RED"
	fi
else
	PrintLn "Updating User Registry..." "BLUE"
	#API_TOKEN="00000000-0000-0000-0000-000000000000"
	API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
	RESP_CODE=$(curl -X PATCH -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H 'Content-Type: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
		--data @resources/87-apicv12-lur-settings.json \
		--output apic-response-data.json \
		--write-out '%{response_code}' \
		$APIC_MGMT_SERVER_URL/api/user-registries/admin/api-manager-lur)
	if [[ "${RESP_CODE}" != "200" ]]
	then
		if [[ "${RESP_CODE}" == "401" ]]
		then
			PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
		else
			PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
			PrintLn "Check API Manager is up and running and properly configured." "RED"
		fi
	else
		PrintLn "User Registry has been upadted." "GREEN"
	fi
	PrintLn "Getting Mail Servers..." "BLUE"
	RESP_CODE=$(curl -X GET -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
		--output apic-response-data.json \
		--write-out '%{response_code}' \
		$APIC_MGMT_SERVER_URL/api/orgs/admin/mail-servers)
	if [[ "${RESP_CODE}" != "200" ]]
	then
		if [[ "${RESP_CODE}" == "401" ]]
		then
			PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
		else
			PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
			PrintLn "Check API Manager is up and running and properly configured." "RED"
		fi
	else
		PrintLn "Validating If Mail Server Exists..." "BLUE"
		MAILSVR_URL=$(jq -r --arg obj_name $APIC_MAILSERVER_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
		if [ -z "$MAILSVR_URL" ]; then
			PrintLn "Creating Mail Server Definition..." "BLUE"
			( echo "cat <<EOF" ; cat templates/template-apic-mail-server.json ;) | \
				MAILSVR_NAME=${APIC_MAILSERVER_NAME} \
				MAILSVR_TITLE=${APIC_MAILSERVER_TITLE} \
				MAILSVR_HOST=${MAILSVR_HOST} \
				MAILSVR_PORT=${MAILSVR_PORT} \
				sh > apic-mail-server.json
			RESP_CODE=$(curl -X POST -s -k \
				--dump-header apic-api-header \
				-H 'Accept: application/json' \
				-H 'Content-Type: application/json' \
				-H "Authorization: Bearer $API_TOKEN" \
				--data @apic-mail-server.json \
				--output apic-response-data.json \
				--write-out '%{response_code}' \
				$APIC_MGMT_SERVER_URL/api/orgs/admin/mail-servers)
			if [[ "${RESP_CODE}" != "201" ]]
			then
				if [[ "${RESP_CODE}" == "401" ]]
				then
					PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
				else
					PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
					PrintLn "Check API Manager is up and running and properly configured." "RED"
				fi
			else
				PrintLn "Mail Server $APIC_MAILSERVER_NAME has been defined." "GREEN"
				MAILSVR_URL=$(jq -r '.url' apic-response-data.json)
			fi
		else
			PrintLn "Mail Server $APIC_MAILSERVER_NAME already exists." "GREEN"
		fi
	fi
	if [ ! -z "$MAILSVR_URL" ]; then
		PrintLn "Creating Cloud Settings Definition..." "BLUE"
		( echo "cat <<EOF" ; cat templates/template-apic-cloud-settings.json ;) | \
			MAILSVR_URL=${MAILSVR_URL} \
			sh > apic-cloud-settings.json
		PrintLn "Updating Cloud Settings..." "BLUE"
		RESP_CODE=$(curl -X PUT -s -k \
			--dump-header apic-api-header \
			-H 'Accept: application/json' \
			-H 'Content-Type: application/json' \
			-H "Authorization: Bearer $API_TOKEN" \
			--data @apic-cloud-settings.json \
			--output apic-response-data.json \
			--write-out '%{response_code}' \
			$APIC_MGMT_SERVER_URL/api/cloud/settings)
		if [[ "${RESP_CODE}" != "200" ]]
		then
			if [[ "${RESP_CODE}" == "401" ]]
			then
				PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
			else
				PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
				PrintLn "Check API Manager is up and running and properly configured." "RED"
			fi
		else
			PrintLn "Cloud Settings have been updated." "GREEN"
		fi
	else
		PrintLn "Can not update Cloud Setting, Mail Server not available." "RED"
	fi
fi

PrintLn "Cleaning up temp files..." "BLUE"
rm -f apic-login.json
rm -f apic-mail-server.json
rm -f apic-cloud-settings.json
rm -f apic-api-header
rm -f apic-response-data.json