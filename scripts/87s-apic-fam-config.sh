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
	PrintLn "Syntax: 87s-apic-fam-config.sh [-h|n|i|k]" "MAGENTA"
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

PrintLn "API Connect Federated API Management configuration." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################

INST_NAME="fam"
DINST_NAME="management"
NS_NAME="tools"
# APIC Local Variables
MAILSVR_HOST='mailpit-smtp.mailpit.svc.cluster.local'
MAILSVR_PORT=1025
ADMINUSER_EMAIL='admin@cp4i.demo.net'
APIC_REALM='admin/default-idp-1'
APIC_ADMIN_USER='admin'
APIC_ADMIN_PWD=''
APIC_ADMIN_ORG='admin'
APIC_MGMT_RUNTIME_NAME='jgr-apic'
APIC_MGMT_RUNTIME_ID="${APIC_MGMT_RUNTIME_NAME}-demo-000"
APIC_MAILSERVER_NAME='mailpit-server'
#APIC_MAILSERVER_NAME='dummy-mail-server'
APIC_MAILSERVER_TITLE='Mail Pit Server'
#APIC_MAILSERVER_TITLE='Dummy Mail Server'
SVC_TLS_CLIENT_PROFILE_NAME='control-plane-api-admin-client-default'
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

FAM_INST_NAME=$INST_NAME
APIC_MGMT_INST_NAME=$DINST_NAME
API_TOKEN=''

FAM_ADMIN_USER='administrator'
FAM_ADMIN_PWD='manage'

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
			INST_NAME=$OPTARG;;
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
#ValidateInstance "$APIC_MGMT_INST_NAME" "ManagementCluster" "$NS_NAME"
ValidateInstance "$INST_NAME" "FederatedAPIManagementCluster" "$NS_NAME"
ValidateInstance "$DINST_NAME" "ManagementCluster" "$NS_NAME"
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
	PrintLn "Getting Cloud Settings..." "BLUE"
	API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
	#API_TOKEN="00000000-0000-0000-0000-000000000000"
	RESP_CODE=$(curl -X GET -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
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
		PrintLn "Validating if Federated API Management is enabled..." "BLUE"
		FAM_STATUS=$(jq -r '.api_cp_setting.enabled' apic-response-data.json)
		if [ "$FAM_STATUS" != "true" ]; then
			PrintLn "Getting TLS Client Profiles..." "BLUE"
			RESP_CODE=$(curl -X GET -s -k \
				--dump-header apic-api-header \
				-H 'Accept: application/json' \
				-H "Authorization: Bearer $API_TOKEN" \
				--output apic-response-data.json \
				--write-out '%{response_code}' \
				$APIC_MGMT_SERVER_URL/api/orgs/admin/tls-client-profiles)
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
				PrintLn "Validating if Federated API Management TLS Client Profile exists..." "BLUE"
				SVC_TLS_CPRO_URL=$(jq -r --arg obj_name $SVC_TLS_CLIENT_PROFILE_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
				if [ ! -z "$SVC_TLS_CPRO_URL" ]; then
					PrintLn "Creating Federated API Managememt Definition..." "BLUE"
					FAM_MGMT_URL="https://$(oc get route ${FAM_INST_NAME}-admin-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
					FAM_UI_URL="https://$(oc get route ${FAM_INST_NAME}-ui-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
					( echo "cat <<EOF" ; cat templates/template-apic-fam-config.json ;) | \
						FAM_MGMT_URL=${FAM_MGMT_URL} \
						SVC_TLS_CPRO_URL=${SVC_TLS_CPRO_URL} \
						FAM_ADMIN_PWD=${FAM_ADMIN_PWD} \
						FAM_ADMIN_USER=${FAM_ADMIN_USER} \
						FAM_UI_URL=${FAM_UI_URL} \
						APIC_MGMT_RUNTIME_ID=${APIC_MGMT_RUNTIME_ID} \
						APIC_MGMT_RUNTIME_NAME=${APIC_MGMT_RUNTIME_NAME} \
						sh > apic-fam-config.json
					PrintLn "Configuring Federated API Management..." "BLUE"
					RESP_CODE=$(curl -X PUT -s -k \
						--dump-header apic-api-header \
						-H 'Accept: application/json' \
						-H 'Content-Type: application/json' \
						-H "Authorization: Bearer $API_TOKEN" \
						--data @apic-fam-config.json \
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
						PrintLn "Federated API Management has been configured." "GREEN"
					fi
				else
					PrintLn "ERROR: Federated API Management TLS Client Profile is not available in your APIC stack. Check your environment and try again." "RED"
				fi
			fi

		else
			PrintLn "Federated API Management is already enabled." "GREEN"
		fi
	fi
fi

PrintLn "Cleaning up temp files..." "BLUE"
rm -f apic-login.json
rm -f apic-fam-config.json
rm -f apic-api-header
rm -f apic-response-data.json