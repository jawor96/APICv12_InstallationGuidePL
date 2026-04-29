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
	PrintLn "Syntax: 07f-apic-initial-config.sh [-h|n|i|d|k]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide APIC Namespace value." "CYAN"
	PrintLn "   i     Provide Analytics Instance name." "CYAN"
	PrintLn "   k     Provide APIC Admin password." "CYAN"
	PrintLn "   d     Provide API Manager Instance name." "CYAN"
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

INST_NAME="analytics"
DINST_NAME="management"
NS_NAME="tools"
# APIC Local Variables
APIC_REALM='admin/default-idp-1'
APIC_ADMIN_USER='admin'
APIC_ADMIN_PWD=''
APIC_ADMIN_ORG='admin'
APIC_A7S_NAME='analytics-service'
A7S_TLS_CLIENT_PROFILE_NAME='analytics-ingestion-default'
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

A7S_INST_NAME=$INST_NAME
APIC_MGMT_INST_NAME=$DINST_NAME
API_TOKEN=''

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:d:k:h"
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
		d) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			DINST_NAME=$OPTARG;;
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
ValidateInstance "$INST_NAME" "AnalyticsCluster" "$NS_NAME"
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
	PrintLn "Getting Analytics Services..." "BLUE"
	API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
	#API_TOKEN="00000000-0000-0000-0000-000000000000"
	RESP_CODE=$(curl -X GET -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
		--output apic-response-data.json \
		--write-out '%{response_code}' \
		$APIC_MGMT_SERVER_URL/api/orgs/admin/availability-zones/availability-zone-default/analytics-services)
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
		PrintLn "Validating If Analytics Service Exists..." "BLUE"
		A7SSVC_URL=$(jq -r --arg obj_name $APIC_A7S_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
		if [ -z "$A7SSVC_URL" ]; then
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
				PrintLn "Validating If Analytics TLS Client Profile Exists..." "BLUE"
				A7S_TLS_CPRO_URL=$(jq -r --arg obj_name $A7S_TLS_CLIENT_PROFILE_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
				if [ ! -z "$A7S_TLS_CPRO_URL" ]; then
					PrintLn "Creating Analytics Service Definition..." "BLUE"
					A7S_AI_URL="https://$(oc get route ${A7S_INST_NAME}-ai-endpoint -n $NS_NAME -o jsonpath='{.spec.host}')"
					( echo "cat <<EOF" ; cat templates/template-apic-analytics-service.json ;) | \
						APIC_A7S_NAME=${APIC_A7S_NAME} \
						A7S_AI_URL=${A7S_AI_URL} \
						A7S_TLS_CPRO_URL=${A7S_TLS_CPRO_URL} \
						sh > apic-analytics-service.json
					PrintLn "Creating Analytics Service..." "BLUE"
					RESP_CODE=$(curl -X POST -s -k \
						--dump-header apic-api-header \
						-H 'Accept: application/json' \
						-H 'Content-Type: application/json' \
						-H "Authorization: Bearer $API_TOKEN" \
						--data @apic-analytics-service.json \
						--output apic-response-data.json \
						--write-out '%{response_code}' \
						$APIC_MGMT_SERVER_URL/api/orgs/admin/availability-zones/availability-zone-default/analytics-services)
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
						PrintLn "Analytics Service $APIC_A7S_NAME has been defined." "GREEN"
					fi
				else
					PrintLn "ERROR: Analytics TLS Client Profile is not available in your APIC stack. Check your environment and try again." "RED"
				fi
			fi
		else
			PrintLn "Analytics Service $APIC_A7S_NAME already exists." "GREEN"
		fi
	fi
fi

PrintLn "Cleaning up temp files..." "BLUE"
rm -f apic-login.json
rm -f apic-analytics-service.json
rm -f apic-api-header
rm -f apic-response-data.json