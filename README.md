

# Pakiet Installation Guide dla API Connect v12

Ten pakiet zawiera wszystkie niezbędne pliki i skrypty do instalacji API Connect v12 na klastrze OpenShift.

>[!IMPORTANT]
>**Repozytorium jest udostępniane w stanie „jak jest” (as‑is), bez żadnej gwarancji, a użytkownik ponosi pełną odpowiedzialność za sposób wykorzystania materiałów, które przedstawiają konkretny, narzucający założenia sposób wdrażania APICv12.**

## Zawartość pakietu

### Główna dokumentacja
- **APICv12InstallGuide_PL.md** - Kompletny przewodnik instalacji z instrukcjami krok po kroku

### Struktura katalogów

```
APICv12_InstallationGuide/
├── APICv12InstallGuide.md              # Główny przewodnik instalacji
├── README.md                        
├── catalog-sources/
│   └── CD/
│       └── 02-common-services-catalog-source.yaml
|       └── 05-datapower-catalog-source.yaml
|       └── 07-api-connect-v12-catalog-source.yaml
├── images/
│   ├── APIC_v12_Topology.png
│   ├── TZCollectionOCPV4APICv12.png
│   └── TZReservationOCPV4APICv12.png
├── instances/
│   └── common/
│       ├── 40-apic-mgmt-instance.yaml
│       ├── 41-apic-dp-api-gwy-instance.yaml
│       ├── 42-apic-dp-v5-gwy-instance.yaml
│       ├── 43-apic-wm-gwy-instance.yaml
│       ├── 44-apic-nano-gwy-instance.yaml
│       ├── 45-apic-cms-dev-portal-instance.yaml
|       |── 46-apim-analytics-instance.yaml
│       ├── 47-apic-fed-mgmt-instance.yaml
│       └── 48-apic-wm-dev-portal-instance.yaml
├── resources/
│   ├── 00-cert-manager-namespace.yaml
│   ├── 00-cert-manager-operatorgroup.yaml
│   ├── 00-cert-manager-subscription.yaml
│   ├── 13h-apic-certs.yaml
│   ├── 30a-mailpit-deployment.yaml
│   ├── 30b-mailpit-services.yaml
│   ├── 30c-mailpit-route.yaml
│   ├── 70a-apic-valkey-crds.yaml
│   ├── 70b-apic-valkey-operator.yaml
│   ├── 70c-apic-valkey-standalone-cr.yaml
│   ├── 70d-apic-nano-gwy-crds.yaml
│   ├── 70e-apic-nano-gwy-operator.yaml
│   └── 87-apicv12-lur-settings.json
├── scripts/
│   ├── 00-cp4i-functions.sh                   # Wspólne funkcje (źródło dla wszystkich skryptów)
│   ├── 02a-cp4i-ns-key-config.sh              # Konfiguracja przestrzeni nazw i klucza uprawniającego
│   ├── 00d-cp4i-operators-install.sh          # Instalacja operatora
│   ├── 00e-cp4i-ckeck-operator-deploy.sh      # Sprawdzanie statusu wdrożenia operatora
│   ├── 00f-cert-manager-operator-install.sh   # Instalacja operatora Cert Manager
│   ├── 00g-cp4i-ckeck-instance-deploy.sh      # Sprawdzanie statusu wdrożenia instancji
│   ├── 30a-mailpit-deploy-mail-server.sh      # Wdrożenie serwera pocztowego
│   ├── 87a-apic-management-inst-deploy.sh     # Wdrożenie API Manager
│   ├── 87j-apic-initial-config.sh             # Początkowa konfiguracja APIC
│   ├── 87k-apic-new-porg-lur.sh               # Tworzenie organizacji dostawcy
│   ├── 87g-apic-analytics-inst-deploy.sh      # Wdrożenie podsystemu Analytics
│   ├── 87l-apic-analytics-config.sh           # Konfiguracja Analytics
│   ├── 87b-apic-dp-api-gw-inst-deploy.sh      # Wdrożenie DataPower API Gateway
│   ├── 87m-apic-dp-api-gateway-config.sh      # Konfiguracja DataPower API Gateway
│   ├── 87c-apic-dp-v5-gw-inst-deploy.sh       # Wdrożenie DataPower v5 Gateway
│   ├── 87n-apic-dp-v5-gateway-config.sh       # Konfiguracja DataPower v5 Gateway
│   ├── 87d-apic-wm-gw-inst-deploy.sh          # Wdrożenie webMethods API Gateway
│   ├── 87o-apic-wm-api-gateway-config.sh      # Konfiguracja webMethods API Gateway
│   ├── 87z-apic-setup-valkey-certs.sh         # Konfiguracja certyfikatów Valkey
│   ├── 87y-apic-valkey-deploy.sh              # Wdrożenie Valkey
│   ├── 87x-apic-nano-gw-operator-deploy.sh    # Wdrożenie operatora Nano Gateway
│   ├── 87e-apic-nano-gw-inst-deploy.sh        # Wdrożenie Nano Gateway
│   ├── 87p-apic-dp-nano-gateway-config.sh     # Konfiguracja Nano Gateway
│   ├── 87f-apic-cms-dev-portal-inst-deploy.sh # Wdrożenie CMS Developer Portal
│   ├── 87q-apic-cms-dev-portal-config.sh      # Konfiguracja CMS Developer Portal
│   ├── 87i-apic-wm-dev-portal-inst-deploy.sh  # Wdrożenie webMethods Developer Portal
│   ├── 87r-apic-wm-dev-portal-config.sh       # Konfiguracja webMethods Developer Portal
│   ├── 87h-apic-fed-mgmt-inst-deploy.sh       # Wdrożenie Federated API Management
│   ├── 87s-apic-fam-config.sh                 # Konfiguracja Federated API Management
│   ├── 87t-apic-porg-config-gtwys.sh          # Konfiguracja bramek organizacji dostawcy
│   ├── 87u-apic-porg-config-ptl.sh            # Konfiguracja portalu organizacji dostawcy
│   └── 87w-apic-config-info.sh                # Pobieranie informacji o konfiguracji APIC
├── subscriptions/
│   └── CD/
│       └── 00-common-services-subscription.yaml
|       └── 04-api-connect-v12-subscription.yaml
└── templates/
    ├── template-apic-analytics-service.json
    ├── template-apic-api-gateway-service.json
    ├── template-apic-cloud-settings.json
    ├── template-apic-dev-portal-service.json
    ├── template-apic-fam-config.json
    ├── template-apic-gtwy-svc-catalog.json
    ├── template-apic-login.json
    ├── template-apic-mail-server.json
    ├── template-apic-nano-gateway-keystore.json
    ├── template-apic-nano-gateway-tls-server-profile.json
    ├── template-apic-ngw-certificate.yaml    
    ├── template-apic-provider-org.json
    ├── template-apic-ptl-svc-catalog.json
    ├── template-apic-user.json
    ├── template-apic-valkey-tls.conf
    └── template-jgr-apicv12-users.json
```

## Wymagania wstępne

Przed użyciem tego pakietu instalacyjnego upewnij się, że masz:

1. Klaster OpenShift (v4.18 lub wyższy) wdrożony w TechZone
2. Zainstalowany interfejs wiersza poleceń `oc`
3. Klucz IBM entitlement key z [Container software library](https://myibm.ibm.com/products-services/containerlibrary)
4. Zalogowany do klastra OpenShift

## Użycie

1. Przejdź do katalogu APICv12_InstallationGuidePL
2. Postępuj zgodnie z instrukcjami krok po kroku w `APICv12InstallGuide.md`
3. Wszystkie skrypty powinny być wykonywane z tego katalogu, aby zapewnić prawidłowe rozwiązywanie ścieżek

## Ważne uwagi

- Wszystkie skrypty korzystają z pliku wspólnych funkcji (`scripts/00-cp4i-functions.sh`)
- Skrypty używają ścieżek względnych do dostępu do zasobów, szablonów i plików instancji
- Pakiet zawiera wszystkie niezbędne manifesty YAML, szablony JSON i pliki konfiguracyjne
- Obrazy, do których odwołuje się przewodnik, są zawarte w katalogu `images/`

## Wsparcie

W przypadku problemów lub pytań zapoznaj się z głównym przewodnikiem instalacji lub dokumentacją IBM.