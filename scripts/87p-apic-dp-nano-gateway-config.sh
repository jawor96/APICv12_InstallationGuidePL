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
	PrintLn "Syntax: 87p-apic-dp-nano-gateway-config.sh [-h|n|i|d|k]" "MAGENTA"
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

PrintLn "API Connect DP Nano Gateway instance configuration." "YELLOW"

############################################################
# Set default values for variables                         #
############################################################

INST_NAME="ngw"
DINST_NAME="management"
NS_NAME="tools"
# APIC Local Variables
APIC_REALM='admin/default-idp-1'
APIC_ADMIN_USER='admin'
APIC_ADMIN_PWD=''
APIC_ADMIN_ORG='admin'
APIC_SVC_NAME='nano-gateway-service'
SVC_TLS_CLIENT_PROFILE_NAME='datapower-nano-gateway-mgmt-client-default'
SVC_TLS_SERVER_PROFILE_NAME='datapower-nano-gateway-tls-server-profile'
KEY_STORE_NAME='datapower-nano-gateway-keystore'
APIC_CMC_USER='integration-admin'
APIC_USER_REGISTRY='integration-keycloak'

DP_NANO_GW_INST_NAME=$INST_NAME
APIC_MGMT_INST_NAME=$DINST_NAME
API_TOKEN=''

APIC_INT_NAME='datapower-nano-gateway'
APIC_A7S_NAME='analytics-service'

GTW_SVC_TYPE='datapower-nano-gateway'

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

#ValidateOpDeployed "datapower-nano"
DP_NANO_OP=$(oc get deployment datapower-nano-operator -n $NS_NAME --ignore-not-found -o jsonpath='{.status.conditions[0].status}')
if [ -z "$DP_NANO_OP" ]; then 
	PrintLn "ERROR: DP Nano Gateway Operator is not installed in OCP Cluster. Check and try again." "RED"
	exit 1
else
	if [ "$DP_NANO_OP" != "True" ]; then
		PrintLn "ERROR: Operator not ready yet. Wait few seconds and try again." "RED"
		exit 1
	else
		PrintLn "INFO: DPNANOGTWY Operator is installed in OCP Cluster." "YELLOW"
	fi
fi

ValidateOpDeployed "apiconnect"
ValidateNS "$NS_NAME" "NOKEY"
#ValidateInstance "$INST_NAME" "APIConnectCluster" "$NS_NAME"
ValidateInstance "$INST_NAME" "NanoGatewayCluster" "$NS_NAME"
ValidateInstance "$DINST_NAME" "ManagementCluster" "$NS_NAME"
#ValidateAPICcli "$INST_NAME" "$NS_NAME"
PressEnter

PrintLn "Preparing Certifcate..." "BLUE"
DP_NANO_GW_DNS="$(oc get route ${DP_NANO_GW_INST_NAME}-nanogw -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
DP_NANO_GW_DNS="${DP_NANO_GW_DNS/wildcard/*}"
( echo "cat <<EOF" ; cat templates/template-apic-ngw-certificate.yaml ;) | \
    DP_NANO_GW_DNS=${DP_NANO_GW_DNS} \
    sh > apic-ngw-certificate.yaml

PrintLn "Creating Nano Gateway Certifcate..." "BLUE"
if [[ -z "$(oc get secret nano-gateway-app-tls --ignore-not-found --no-headers -n $NS_NAME)" ]]; then
	oc apply -f apic-ngw-certificate.yaml -n $NS_NAME
else
	PrintLn "Nano Gateway Certificate nano-gateway-app already exists." "GREEN"
fi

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
if [[ "${RESP_CODE}" != "200" ]]; then
	if [[ "${RESP_CODE}" == "401" ]]; then
		PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
	else
		PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
		PrintLn "Check API Manager is up and running and properly configured." "RED"
	fi
else
	PrintLn "Getting Gateway Services..." "BLUE"
	API_TOKEN=$(jq -r '.access_token' apic-response-data.json)
	#API_TOKEN="00000000-0000-0000-0000-000000000000"
	RESP_CODE=$(curl -X GET -s -k \
		--dump-header apic-api-header \
		-H 'Accept: application/json' \
		-H "Authorization: Bearer $API_TOKEN" \
		--output apic-response-data.json \
		--write-out '%{response_code}' \
		$APIC_MGMT_SERVER_URL/api/orgs/admin/availability-zones/availability-zone-default/gateway-services)
	if [[ "${RESP_CODE}" != "200" ]]; then
		if [[ "${RESP_CODE}" == "401" ]]; then
			PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
		else
			PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
			PrintLn "Check API Manager is up and running and properly configured." "RED"
		fi
	else
		PrintLn "Validating if Gateway Service Exists..." "BLUE"
		SVC_URL=$(jq -r --arg obj_name $APIC_SVC_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
		if [ -z "$SVC_URL" ]; then
			PrintLn "Getting Integration Gateway Services..." "BLUE"
			RESP_CODE=$(curl -X GET -s -k \
				--dump-header apic-api-header \
				-H 'Accept: application/json' \
				-H "Authorization: Bearer $API_TOKEN" \
				--output apic-response-data.json \
				--write-out '%{response_code}' \
				$APIC_MGMT_SERVER_URL/api/cloud/integrations/gateway-service)
			if [[ "${RESP_CODE}" != "200" ]]; then
				if [[ "${RESP_CODE}" == "401" ]]; then
					PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
				else
					PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
					PrintLn "Check API Manager is up and running and properly configured." "RED"
				fi
			else
				PrintLn "Validating if DP Nano Gateway Integration Service Exists..." "BLUE"
				INT_URL=$(jq -r --arg obj_name $APIC_INT_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
				if [ ! -z "$INT_URL" ]; then
					PrintLn "Getting TLS Client Profiles..." "BLUE"
					RESP_CODE=$(curl -X GET -s -k \
						--dump-header apic-api-header \
						-H 'Accept: application/json' \
						-H "Authorization: Bearer $API_TOKEN" \
						--output apic-response-data.json \
						--write-out '%{response_code}' \
						$APIC_MGMT_SERVER_URL/api/orgs/admin/tls-client-profiles)
					if [[ "${RESP_CODE}" != "200" ]]; then
						if [[ "${RESP_CODE}" == "401" ]]; then
							PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
						else
							PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
							PrintLn "Check API Manager is up and running and properly configured." "RED"
						fi
					else
						PrintLn "Validating if DP Nano Gateway TLS Client Profile exists..." "BLUE"
						SVC_TLS_CPRO_URL=$(jq -r --arg obj_name $SVC_TLS_CLIENT_PROFILE_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
						if [ ! -z "$SVC_TLS_CPRO_URL" ]; then
							PrintLn "Getting TLS Server Profiles..." "BLUE"
							RESP_CODE=$(curl -X GET -s -k \
								--dump-header apic-api-header \
								-H 'Accept: application/json' \
								-H "Authorization: Bearer $API_TOKEN" \
								--output apic-response-data.json \
								--write-out '%{response_code}' \
								$APIC_MGMT_SERVER_URL/api/orgs/admin/tls-server-profiles)
							if [[ "${RESP_CODE}" != "200" ]]; then
								if [[ "${RESP_CODE}" == "401" ]]; then
									PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
								else
									PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
									PrintLn "Check API Manager is up and running and properly configured." "RED"
								fi
							else
								PrintLn "Validating if DP Nano Gateway TLS Server Profile exists..." "BLUE"
								SVC_TLS_SPRO_URL=$(jq -r --arg obj_name $SVC_TLS_SERVER_PROFILE_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
								if [ -z "$SVC_TLS_SPRO_URL" ]; then
									PrintLn "Getting Key Stores..." "BLUE"
									RESP_CODE=$(curl -X GET -s -k \
										--dump-header apic-api-header \
										-H 'Accept: application/json' \
										-H "Authorization: Bearer $API_TOKEN" \
										--output apic-response-data.json \
										--write-out '%{response_code}' \
										$APIC_MGMT_SERVER_URL/api/orgs/admin/keystores)
									if [[ "${RESP_CODE}" != "200" ]]; then
										if [[ "${RESP_CODE}" == "401" ]]; then
											PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
										else
											PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
											PrintLn "Check API Manager is up and running and properly configured." "RED"
										fi
									else
										PrintLn "Validating if DP Nano Gateway Key Store exists..." "BLUE"
										KEY_STORE_URL=$(jq -r --arg obj_name $KEY_STORE_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
										if [ -z "$KEY_STORE_URL" ]; then
											PrintLn "Creating Key Store $KEY_STORE_NAME ..." "BLUE"
											oc extract secret/nano-gateway-app-tls -n $NS_NAME --keys=tls.crt
											oc extract secret/nano-gateway-app-tls -n $NS_NAME --keys=tls.key
											cat tls.crt tls.key > tls-combined.pem
											DP_NGW_CERT=$(awk 'NF {sub(/\r/, ""); printf "%s\\n",$0;}' tls-combined.pem)
											( echo "cat <<EOF" ; cat templates/template-apic-nano-gateway-keystore.json ;) | \
												DP_NGW_CERT=${DP_NGW_CERT} \
												sh > apic-nano-gateway-keystore.json
											RESP_CODE=$(curl -X POST -s -k \
												--dump-header apic-api-header \
												-H 'Accept: application/json' \
												-H 'Content-Type: application/json' \
												-H "Authorization: Bearer $API_TOKEN" \
												--data @apic-nano-gateway-keystore.json \
												--output apic-response-data.json \
												--write-out '%{response_code}' \
												$APIC_MGMT_SERVER_URL/api/orgs/admin/keystores)
											if [[ "${RESP_CODE}" != "201" ]]; then
												if [[ "${RESP_CODE}" == "401" ]]; then
													PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
												else
													PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
													PrintLn "Check API Manager is up and running and properly configured." "RED"
												fi
											else
												PrintLn "Key Store $KEY_STORE_NAME has been defined." "GREEN"
												KEY_STORE_URL=$(jq -r '.url' apic-response-data.json)
											fi
										else
											PrintLn "Key Store $KEY_STORE_NAME already exists." "GREEN"
										fi
										PrintLn "Creating TLS Server Profile $SVC_TLS_SERVER_PROFILE_NAME ..." "BLUE"
										( echo "cat <<EOF" ; cat templates/template-apic-nano-gateway-tls-server-profile.json ;) | \
											KEYSTORE_URL=${KEY_STORE_URL} \
											sh > apic-nano-gateway-tls-server-profile.json
										RESP_CODE=$(curl -X POST -s -k \
											--dump-header apic-api-header \
											-H 'Accept: application/json' \
											-H 'Content-Type: application/json' \
											-H "Authorization: Bearer $API_TOKEN" \
											--data @apic-nano-gateway-tls-server-profile.json \
											--output apic-response-data.json \
											--write-out '%{response_code}' \
											$APIC_MGMT_SERVER_URL/api/orgs/admin/tls-server-profiles)
										if [[ "${RESP_CODE}" != "201" ]]; then
											if [[ "${RESP_CODE}" == "401" ]]; then
												PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
											else
												PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
												PrintLn "Check API Manager is up and running and properly configured." "RED"
											fi
										else
											PrintLn "TLS Server Profile $SVC_TLS_SERVER_PROFILE_NAME has been defined." "GREEN"
											SVC_TLS_SPRO_URL=$(jq -r '.url' apic-response-data.json)
										fi
									fi
								else
									PrintLn "TLS Server Profile $SVC_TLS_SERVER_PROFILE_NAME already exists." "GREEN"
								fi
								PrintLn "Getting Analytics Services..." "BLUE"
								RESP_CODE=$(curl -X GET -s -k \
									--dump-header apic-api-header \
									-H 'Accept: application/json' \
									-H "Authorization: Bearer $API_TOKEN" \
									--output apic-response-data.json \
									--write-out '%{response_code}' \
									$APIC_MGMT_SERVER_URL/api/orgs/admin/availability-zones/availability-zone-default/analytics-services)
								if [[ "${RESP_CODE}" != "200" ]]; then
									if [[ "${RESP_CODE}" == "401" ]]; then
										PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
									else
										PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
										PrintLn "Check API Manager is up and running and properly configured." "RED"
									fi
								else
									PrintLn "Validating if Analytics Service Exists..." "BLUE"
									A7SSVC_URL=$(jq -r --arg obj_name $APIC_A7S_NAME '.results[] | select(.name == $obj_name) | .url' apic-response-data.json)
									if [ -z "$A7SSVC_URL" ]; then
										jq 'del(.analytics_service_url, .ai_gateway_enabled, .runtime_name, .runtime_id)' templates/template-apic-api-gateway-service.json > temp-apic-api-gateway-service.json
									else
										jq 'del(.ai_gateway_enabled, .runtime_name, .runtime_id)' templates/template-apic-api-gateway-service.json > temp-apic-api-gateway-service.json
									fi
									PrintLn "Creating Nano Gateway Service Definition..." "BLUE"
									DP_NANO_GW_MGMT_URL="https://$(oc get route ${DP_NANO_GW_INST_NAME}-mgmt-endpoint -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
									DP_NANO_GW_URL="https://$(oc get route ${DP_NANO_GW_INST_NAME}-nanogw -n $NS_NAME --ignore-not-found -o jsonpath='{.spec.host}')"
									DP_NANO_GW_URL="${DP_NANO_GW_URL/wildcard/*}"
									( echo "cat <<EOF" ; cat temp-apic-api-gateway-service.json ;) | \
										GTW_SVC_TYPE=${GTW_SVC_TYPE} \
										APIC_SVC_NAME=${APIC_SVC_NAME} \
										INT_URL=${INT_URL} \
										GW_MGMT_URL=${DP_NANO_GW_MGMT_URL} \
										GW_URL=${DP_NANO_GW_URL} \
										SVC_TLS_CPRO_URL=${SVC_TLS_CPRO_URL} \
										SVC_TLS_SPRO_URL=${SVC_TLS_SPRO_URL} \
										A7SSVC_URL=${A7SSVC_URL} \
										sh > apic-api-gateway-service.json
									PrintLn "Creating wM API Gateway Service..." "BLUE"
									RESP_CODE=$(curl -X POST -s -k \
										--dump-header apic-api-header \
										-H 'Accept: application/json' \
										-H 'Content-Type: application/json' \
										-H "Authorization: Bearer $API_TOKEN" \
										--data @apic-api-gateway-service.json \
										--output apic-response-data.json \
										--write-out '%{response_code}' \
										$APIC_MGMT_SERVER_URL/api/orgs/admin/availability-zones/availability-zone-default/gateway-services)
									if [[ "${RESP_CODE}" != "201" ]]; then
										if [[ "${RESP_CODE}" == "401" ]]; then
											PrintLn "APIC Credentials are not valid. Check the values and correct them." "RED"
										else
											PrintLn "There is a problem accessing API Manager. Response code $RESP_CODE" "RED"
											PrintLn "Check API Manager is up and running and properly configured." "RED"
										fi
									else
										PrintLn "DP Nano Gateway Service $APIC_SVC_NAME has been defined." "GREEN"
									fi
								fi
							fi
						else
							PrintLn "ERROR: DP Nano Gateway TLS Client Profile is not available in your APIC stack. Check your environment and try again." "RED"
						fi
					fi
				else
					PrintLn "ERROR: DP Nano Gateway Integration Service is not available in your APIC stack. Check your environment and try again." "RED"
				fi
			fi
		else
			PrintLn "Gateway Service $APIC_SVC_NAME already exists." "GREEN"
		fi
	fi
fi

PrintLn "Cleaning up temp files..." "BLUE"
rm -f apic-ngw-certificate.yaml
rm -f tls.crt
rm -f tls.key
rm -f tls-combined.pem
rm -f apic-nano-gateway-keystore.json
rm -f apic-nano-gateway-tls-server-profile.json
rm -f apic-login.json
rm -f temp-apic-api-gateway-service.json
rm -f apic-api-gateway-service.json
rm -f apic-api-header
rm -f apic-response-data.json