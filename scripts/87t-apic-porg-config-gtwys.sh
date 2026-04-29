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
	PrintLn "Syntax: 07f-apic-initial-config.sh [-h|n|i|k|p|u]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide APIC Namespace value." "CYAN"
	PrintLn "   i     Provide APIC Instance name." "CYAN"
	PrintLn "   u     Provide Provider Orgnanization user" "CYAN"
	PrintLn "   k     Provide Provider Organization user password." "CYAN"
	PrintLn "   p     Provide Provider Organization name." "CYAN"
}

############################################################
############################################################
# Main program                                             #
############################################################
############################################################

PrintLn "API Connect Provider Organization configuration." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################

INST_NAME="apim-demo"
NS_NAME="tools"
# APIC Local Variables
APIC_REALM='provider/default-idp-2'
PORG_USER_NAME=''
PORG_USER_PWD=''
PORG_NAME=''
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

APIC_MGMT_INST_NAME='management'
API_TOKEN=''

GTWY_SVC_NAMES=(api-gateway-service nano-gateway-service wm-gateway-service)

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:k:p:u:h"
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
			PORG_USER_PWD=$OPTARG;;
		p) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			PORG_NAME=$OPTARG;;
		u) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			PORG_USER_NAME=$OPTARG;;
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

# Validate User Information
PrintLn "Checking User Information..." "BLUE"
if [ ! -z "$PORG_USER_NAME" ]; then
	if [ -z "$PORG_USER_PWD" ]; then
		PrintLn "ERROR: When user is provided, a password is required." "RED"
		exit 1
	else
		if [ -z "$PORG_NAME" ]; then
			PrintLn "ERROR: When user is provided, the provider organization is required." "RED"
			exit 1
		else
			PrintLn "INFO: Provider Organization is set to $PORG_NAME" "YELLOW"
			PrintLn "INFO: User name id is set to $PORG_USER_NAME" "YELLOW"
			PrintLn "INFO: User password is set to $PORG_USER_PWD" "YELLOW"
			PressEnter
		fi
	fi
else
	if [ ! -z "$PORG_USER_PWD" ]; then
		PrintLn "WARNING: Password was provided without user. Password will be ignored" "MAGENTA"
	else
		if [ ! -z "$PORG_NAME" ]; then
			PrintLn "WARNING: Provider Organization was provided without user. Value will be ignored" "MAGENTA"
		fi
	fi
fi

PrintLn "Checking pre-requisites..." "BLUE"
ValidateJQ
ValidateOC
#ValidateOpDeployed "datapower"
ValidateOpDeployed "apiconnect"
ValidateNS "$NS_NAME" "NOKEY"
#ValidateInstance "$INST_NAME" "APIConnectCluster" "$NS_NAME"
ValidateInstance "$APIC_MGMT_INST_NAME" "ManagementCluster" "$NS_NAME"
#ValidateAPICcli "$INST_NAME" "$NS_NAME"
PressEnter

PrintLn "Preparing User(s) access info." "BLUE"
if [ -z "$PORG_USER_NAME" ]; then
	CONFIG_DATA=$(oc get secret porg-lur-users-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.porg-lur-users-config\.json}')
	if [ ! -z "$CONFIG_DATA" ]; then
		echo $CONFIG_DATA | base64 -d > porg-lur-users-info.json
	else
		PrintLn "ERROR: User(s) info is not available. Provider Organization configuration hasn't been completed or secret was deleted." "RED"
		exit 1
	fi
else
	jq --arg user_name $PORG_USER_NAME --arg user_pwd $PORG_USER_PWD '.users += [{"userId": $user_name, "password": $user_pwd}]' templates/template-jgr-apicv12-users.json > temp-porg-lur-users-info.json
	jq --arg user_name $USER_NAME --arg porg_name $PORG_NAME '.users |= map(if .userId == $user_name then .porgName |= (. // [] ) + [$porg_name] else . end)' temp-porg-lur-users-info.json > new-porg-lur-users-info.json
	rm -f temp-porg-lur-users-info.json
fi
PrintLn "Getting APIC access info." "BLUE"
APIC_MGMT_SERVER_URL="https://"$(oc get route "${APIC_MGMT_INST_NAME}-platform-api" -n $NS_NAME -o jsonpath="{.spec.host}" --ignore-not-found)
oc get secret "${APIC_MGMT_INST_NAME}-cli-cred" -n $NS_NAME -o jsonpath="{.data.credential\\.json}" | base64 -d > credential.json
CLIENT_ID=$(jq -r '.id' credential.json)
CLIENT_SECRET=$(jq -r '.secret' credential.json)
rm -f credential.json
NUM_USERS=$(jq '.users | length' porg-lur-users-info.json)
for USER_IND in $(seq 1 $NUM_USERS); do
	PrintLn "Preparing APIC login info." "BLUE"
	PORG_USER_NAME=$(jq --argjson i $((USER_IND - 1)) -r '.users[$i].userId' porg-lur-users-info.json)
	PORG_USER_PWD=$(jq --argjson i $((USER_IND - 1)) -r '.users[$i].password' porg-lur-users-info.json)
	( echo "cat <<EOF" ; cat templates/template-apic-login.json ;) | \
		CLIENT_ID=${CLIENT_ID} \
		CLIENT_SECRET=${CLIENT_SECRET} \
		APIC_ADMIN_PWD=${PORG_USER_PWD} \
		APIC_REALM=${APIC_REALM} \
		APIC_ADMIN_USER=${PORG_USER_NAME} \
		sh > apic-login.json
	PrintLn "Login to APIC with User $PORG_USER_NAME to Provider Organization..." "BLUE"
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
		API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
		#API_TOKEN="00000000-0000-0000-0000-000000000000"
		jq --arg user_name $PORG_USER_NAME '.users | .[] | select(.userId == $user_name).porgName' porg-lur-users-info.json > porgs-info.json
		NUM_PORGS=$(jq 'length' porgs-info.json)
		for PORG_IND in $(seq 1 $NUM_PORGS); do
			PORG_NAME=$(jq --argjson i $((PORG_IND - 1)) -r '.[$i]' porgs-info.json)
			PrintLn "Getting Gateway Services in Provider Organization $PORG_NAME..." "BLUE"
			RESP_CODE=$(curl -X GET -s -k \
				--dump-header apic-api-header \
				-H 'Accept: application/json' \
				-H "Authorization: Bearer $API_TOKEN" \
				--output apic-response-data.json \
				--write-out '%{response_code}' \
				$APIC_MGMT_SERVER_URL/api/orgs/$PORG_NAME/gateway-services)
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
				cp apic-response-data.json gtwy-svcs-porg-list.json
				PrintLn "Getting Gateway Services in Sandbox Catalog..." "BLUE"
				RESP_CODE=$(curl -X GET -s -k \
					--dump-header apic-api-header \
					-H 'Accept: application/json' \
					-H "Authorization: Bearer $API_TOKEN" \
					--output apic-response-data.json \
					--write-out '%{response_code}' \
					$APIC_MGMT_SERVER_URL/api/catalogs/$PORG_NAME/sandbox/configured-gateway-services)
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
					cp apic-response-data.json gtwy-svcs-catalog-list.json
					for GSN in "${GTWY_SVC_NAMES[@]}"; do
						PrintLn "Validating if Gateway Service exists in Sandbox Catalog..." "BLUE"
						GTWY_SVC_URL=$(jq -r --arg obj_name $GSN '.results[] | select(.name == $obj_name) | .url' gtwy-svcs-catalog-list.json)
						if [ -z "$GTWY_SVC_URL" ]; then
							GTWY_SVC_URL=$(jq -r --arg obj_name $GSN '.results[] | select(.name == $obj_name) | .url' gtwy-svcs-porg-list.json)
							if [ ! -z "$GTWY_SVC_URL" ]; then
								PrintLn "Adding Gateway Service $GSN to Sandbox Catalog..." "BLUE"
								( echo "cat <<EOF" ; cat templates/template-apic-gtwy-svc-catalog.json ;) | \
									GTWY_SVC_URL=${GTWY_SVC_URL} \
									sh > apic-gtwy-svc-catalog.json
								RESP_CODE=$(curl -X POST -s -k \
									--dump-header apic-api-header \
									-H 'Accept: application/json' \
									-H 'Content-Type: application/json' \
									-H "Authorization: Bearer $API_TOKEN" \
									--data @apic-gtwy-svc-catalog.json \
									--output apic-response-data.json \
									--write-out '%{response_code}' \
									$APIC_MGMT_SERVER_URL/api/catalogs/$PORG_NAME/sandbox/configured-gateway-services)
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
									PrintLn "Gateway Service $GSN has been added to Sandbox Catalog in POrg $PORG_NAME." "GREEN"
								fi
								rm -f apic-gtwy-svc-catalog.json
							else
								PrintLn "Gateway Service $GSN is not available in environment. Check and try again." "MAGENTA"
							fi
						else
							PrintLn "Gateway Service $GSN already exists in Sandbox Catalog in POrg $PORG_NAME." "GREEN"
						fi
					done
					rm -f gtwy-svcs-catalog-list.json
				fi
				rm -f gtwy-svcs-porg-list.json
			fi
		done
		rm -f porgs-info.json
	fi
	rm -f apic-login.json
done

PrintLn "Cleaning up temp files..." "BLUE"
rm -f porg-lur-users-info.json
rm -f apic-api-header
rm -f apic-response-data.json