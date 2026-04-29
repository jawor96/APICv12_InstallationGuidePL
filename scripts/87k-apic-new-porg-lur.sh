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
	PrintLn "Syntax: 07f-apic-initial-config.sh [-h|n|i|k|p|w|u]" "MAGENTA"
	PrintLn "Options:" "GREEN"
	PrintLn "   h     Print this Help." "CYAN"
	PrintLn "   n     Provide APIC Namespace value." "CYAN"
	PrintLn "   i     Provide APIC Instance name." "CYAN"
	PrintLn "   k     Provide APIC Admin password." "CYAN"
	PrintLn "   p     Provide Provider Organization name." "CYAN"
	PrintLn "   w     Provide Provider Organization title." "CYAN"
	PrintLn "   u     Provide User information (<user-id>,<user-email>,<user-fname>,<user-lname>)." "CYAN"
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
APIC_REALM='admin/default-idp-1'
APIC_ADMIN_USER='admin'
APIC_ADMIN_PWD=''
APIC_ADMIN_ORG='admin'
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

APIC_MGMT_INST_NAME='management'
API_TOKEN=''

PORG_NAME='user-demo-org'
PORG_TITLE='USER Demo Provider Org'
USER_INFO=''

############################################################
# Process the input options. Add options as needed.        #
############################################################
OPTSTRING=":n:i:k:p:u:w:h"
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
		p) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			PORG_NAME=$OPTARG;;
		w) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			PORG_TITLE=$OPTARG;;
		u) # Update instance value
			if [[ "$OPTARG" == -* ]]; then
				PrintLn "ERROR: Option -$option requires an argument, but received another option: $OPTARG" "RED"
				Help
				exit 1
			fi
			USER_INFO=$OPTARG;;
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
if [ -z "$USER_INFO" ]; then
	PrintLn "ERROR: User Information is mandatory." "RED"
	exit 1
else
	IFS=',' read -r USER_NAME USER_EMAIL USER_FNAME USER_LNAME <<< "$USER_INFO"
	unset IFS
	if [ "$USER_NAME" == "<user-id>" ] || [ "$USER_EMAIL" == "<user-email>" ] || [ "$USER_FNAME" == "<user-fname>" ] || [ "$USER_LNAME" == "<user-lname>" ]; then
		PrintLn "ERROR: User Information data is not valid. Replace sample data from guide." "RED"
		exit 1
	else
		if [ -z "$USER_NAME" ] || [ -z "$USER_EMAIL" ] || [ -z "$USER_FNAME" ] || [ -z "$USER_LNAME" ]; then
			PrintLn "ERROR: User Information data is not correct. Some values are missing. Check and try again." "RED"
			exit 1
		else
			EMAIL_REGEX="^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,4}$"
			if [[ "$USER_EMAIL" =~ $EMAIL_REGEX ]]; then
				PrintLn "INFO: User name id is set to $USER_NAME" "YELLOW"
				PrintLn "INFO: User email is set to $USER_EMAIL" "YELLOW"
				PrintLn "INFO: User first name is set to $USER_FNAME" "YELLOW"
				PrintLn "INFO: User last name is set to $USER_LNAME" "YELLOW"
			else
				PrintLn "ERROR: User email $USER_EMAIL is not valid. Check and try again." "RED"
				exit 1
			fi
		fi
	fi
fi
PressEnter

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
	PrintLn "Getting Users..." "BLUE"
	API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
	#API_TOKEN="00000000-0000-0000-0000-000000000000"
	RESP_CODE=$(curl -X GET -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
		--output apic-response-data.json \
		--write-out '%{response_code}' \
		$APIC_MGMT_SERVER_URL/api/user-registries/admin/api-manager-lur/users)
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
		PrintLn "Validating If User Exists..." "BLUE"
		USER_URL=$(jq -r --arg obj_name $USER_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
		if [ -z "$USER_URL" ]; then
			PrintLn "Generating user password..." "BLUE"
			if [ "$MSYSTEM" != "MINGW64" ]; then
				USER_PWD=$(uuidgen | tr '[:upper:]' '[:lower:]' | tr -d '-');
			else
				# Windows git bash doesn't have uuidgen in some cases
				USER_PWD=$(powershell -Command '[guid]::NewGuid().ToString()' | tr '[:upper:]' '[:lower:]' | tr -d '-');
			fi
			PrintLn "Creating User Definition..." "BLUE"
			( echo "cat <<EOF" ; cat templates/template-apic-user.json ;) | \
				USER_NAME=${USER_NAME} \
				USER_EMAIL=${USER_EMAIL} \
				USER_FNAME=${USER_FNAME} \
				USER_LNAME=${USER_LNAME} \
				USER_PWD=${USER_PWD} \
				sh > apic-user.json
			RESP_CODE=$(curl -X POST -s -k \
				--dump-header apic-api-header \
				-H 'Accept: application/json' \
				-H 'Content-Type: application/json' \
				-H "Authorization: Bearer $API_TOKEN" \
				--data @apic-user.json \
				--output apic-response-data.json \
				--write-out '%{response_code}' \
				$APIC_MGMT_SERVER_URL/api/user-registries/admin/api-manager-lur/users)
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
				PrintLn "User $USER_NAME has been created." "GREEN"
				USER_URL=$(jq -r '.url' apic-response-data.json)
				#####
				CONFIG_DATA=$(oc get secret porg-lur-users-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.porg-lur-users-config\.json}')
				if [ -z "$CONFIG_DATA" ]; then
					jq --arg user_name $USER_NAME --arg user_pwd $USER_PWD '.users += [{"userId": $user_name, "password": $user_pwd}]' templates/template-jgr-apicv12-users.json > temp-porg-lur-users-info.json
					oc create secret generic porg-lur-users-info -n $NS_NAME --from-file=porg-lur-users-config.json=temp-porg-lur-users-info.json
				else
					echo $CONFIG_DATA | base64 -d > template-jgr-apicv12-users.json
					jq --arg user_name $USER_NAME --arg user_pwd $USER_PWD '.users += [{"userId": $user_name, "password": $user_pwd}]' template-jgr-apicv12-users.json > temp-porg-lur-users-info.json
					rm -f template-jgr-apicv12-users.json
					oc delete secret porg-lur-users-info -n $NS_NAME
					oc create secret generic porg-lur-users-info -n $NS_NAME --from-file=porg-lur-users-config.json=temp-porg-lur-users-info.json
				fi
				rm -f temp-porg-lur-users-info.json
				#####
				#oc create secret generic porg-lur-user-info -n $NS_NAME --from-literal=user-id=$USER_NAME --from-literal=password=$USER_PWD
				#####
				PrintLn "Password for $USER_NAME is: $USER_PWD" "CYAN"
				PrintLn "INFO: Write down this information to access API Manager later on once everything is ready." "YELLOW"
				PressEnter
			fi
		else
			PrintLn "User $USER_NAME already exists." "GREEN"
			#####
			CONFIG_DATA=$(oc get secret porg-lur-users-info -n $NS_NAME --ignore-not-found -o jsonpath='{.data.porg-lur-users-config\.json}')
			if [ ! -z "$CONFIG_DATA" ]; then
				echo $CONFIG_DATA | base64 -d > temp-porg-lur-users-info.json
				PORG_USER_ID=$(jq --arg user_name $USER_NAME '.users | .[] | select(.userId == $user_name).userId' temp-porg-lur-users-info.json)
				if [ -z "$PORG_USER_ID" ]; then
					PrintLn "WARNING: User was created manually. POrg won't be configured with scripts." "MAGENTA"
				else
					PORG_USER_PWD=$(jq -r --arg user_name $USER_NAME '.users | .[] | select(.userId == $user_name).password' temp-porg-lur-users-info.json)
					if [ ! -z "$PORG_USER_PWD" ]; then
						PrintLn "Password for $USER_NAME is: $PORG_USER_PWD" "CYAN"
					else
						PrintLn "ERROR: Password is empty. Check if config secret has been modified." "RED"
					fi
				fi
				rm -f temp-porg-lur-users-info.json
			else
				PrintLn "WARNING: User was created manually. POrg won't be configured with scripts." "MAGENTA"
			fi
			#####
			#PORG_USER_ID=$(oc get secret porg-lur-user -n $NS_NAME --ignore-not-found -o jsonpath='{.data.user-id}' | base64 -d)
			#if [ "$USER_NAME" != "$PORG_USER_ID" ]; then
			#	PrintLn "ERROR: User does not match with stored value." "RED"
			#else
			#	PORG_USER_PWD=$(oc get secret porg-lur-user -n $NS_NAME --ignore-not-found -o jsonpath='{.data.password}' | base64 -d)
			#	if [ ! -z "$PORG_USER_PWD" ]; then
			#		PrintLn "Password for $USER_NAME is: $PORG_USER_PWD" "CYAN"
			#	else
			#		PrintLn "ERROR: Password is empty." "RED"
			#	fi
			#fi
			#####
		fi
	fi
	if [ ! -z "$USER_URL" ]; then
		PrintLn "Getting Provider Organizations..." "BLUE"
		RESP_CODE=$(curl -X GET -s -k \
			--dump-header apic-api-header \
			-H 'Accept: application/json' \
			-H "Authorization: Bearer $API_TOKEN" \
			--output apic-response-data.json \
			--write-out '%{response_code}' \
			$APIC_MGMT_SERVER_URL/api/cloud/orgs)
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
			PrintLn "Validating If Provider Organization Exists..." "BLUE"
			PORG_URL=$(jq -r --arg obj_name $PORG_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
			if [ -z "$PORG_URL" ]; then
				PrintLn "Creating Provider Organization Definition..." "BLUE"
				( echo "cat <<EOF" ; cat templates/template-apic-provider-org.json ;) | \
					PORG_NAME=${PORG_NAME} \
					PORG_TITLE=${PORG_TITLE} \
					USER_URL=${USER_URL} \
					sh > apic-provider-org.json
				PrintLn "Creating Provider Organization..." "BLUE"
				RESP_CODE=$(curl -X POST -s -k \
					--dump-header apic-api-header \
					-H 'Accept: application/json' \
					-H 'Content-Type: application/json' \
					-H "Authorization: Bearer $API_TOKEN" \
					--data @apic-provider-org.json \
					--output apic-response-data.json \
					--write-out '%{response_code}' \
					$APIC_MGMT_SERVER_URL/api/cloud/orgs)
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
					PrintLn "Provider Organization $PORG_NAME has been created." "GREEN"
					#####
					oc get secret porg-lur-users-info -n $NS_NAME -o jsonpath='{.data.porg-lur-users-config\.json}' | base64 -d > temp-porg-lur-users-info.json
					jq --arg user_name $USER_NAME --arg porg_name $PORG_NAME '.users |= map(if .userId == $user_name then .porgName |= (. // [] ) + [$porg_name] else . end)' temp-porg-lur-users-info.json > new-porg-lur-users-info.json
					rm -f temp-porg-lur-users-info.json
					oc delete secret porg-lur-users-info -n $NS_NAME
					oc create secret generic porg-lur-users-info -n $NS_NAME --from-file=porg-lur-users-config.json=new-porg-lur-users-info.json
					#####
					#oc get secret porg-lur-user-info -n $NS_NAME -o json > porg-lur-use-info.json
					#jq 'del(.metadata.creationTimestamp, .metadata.resourceVersion, .metadata.uid)' porg-lur-use-info.json > temp-porg-lur-use-info.json
					#rm -f porg-lur-use-info.json
					#DATA_B64=$(echo "$PORG_NAME" | base64)
					#jq --arg data_b64 $DATA_B64 '.data += {"porg-name":($data_b64)}' temp-porg-lur-use-info.json > new-porg-lur-use-info.json
					#rm -f temp-porg-lur-use-info.json
					#oc delete secret porg-lur-user-info -n $NS_NAME
					#oc apply -f new-porg-lur-use-info.json
					#####
					rm -f new-porg-lur-users-info.json
				fi
			else
				PrintLn "Provider Organization $PORG_NAME already exists." "GREEN"
			fi
		fi
	else
		PrintLn "Can not create Provider Organization, User $USER_NAME not available." "RED"
	fi
fi

PrintLn "Cleaning up temp files..." "BLUE"
rm -f apic-login.json
rm -f apic-user.json
rm -f apic-provider-org.json
rm -f apic-api-header
rm -f apic-response-data.json