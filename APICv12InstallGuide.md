# Przewodnik instalacji API Connect v12

>[!IMPORTANT]
>**Repozytorium jest udostępniane w stanie „jak jest” (as‑is), bez żadnej gwarancji, a użytkownik ponosi pełną odpowiedzialność za sposób wykorzystania materiałów, które przedstawiają konkretny, narzucający założenia sposób wdrażania APICv12.**

To repozytorium zawiera zasoby pomocne w instalacji API Connect v12 na klastrze OCP wdrożonym w TechZone.

Aby te zasoby działały, potrzebujesz klastra OCP w TechZone używającego szablonu **OpenShift Cluster (OCP-V) - IBM Cloud**, który jest częścią kolekcji *TechZone Certified Base Images* w sekcji *Base Openshift*. Możesz uzyskać dostęp do kolekcji klikając [tutaj](https://techzone.ibm.com/collection/tech-zone-certified-base-images/journey-base-open-shift).

![Kolekcja TechZone](images/TZCollectionOCPV4APICv12.png)

Podczas dokonywania rezerwacji wybierz **v4.18** dla wersji OCP, która jest minimalną wersją wymaganą przez APIC v12 oraz 5 węzłów z 16 rdzeniami i 64 GB pamięci jako minimum. Poniższy screen pokazuje zalecane wartości.

![Rezerwacja TechZone OCP-V](images/TZReservationOCPV4APICv12.png)

Aby użyć tego repozytorium, musisz mieć zainstalowany `oc` na swoim komputerze. Gdy klaster będzie gotowy i zalogujesz się do niego, pobierz polecenie logowania, aby rozpocząć.

Należy zauważyć, że jest to autorski, konkretny sposób deployu APIC v12, który niekoniecznie pasuje do każdego przypadku wdrażania. Na przykład wdrażam każdy komponent w tej samej przestrzeni nazw z najmniejszymi profilami dla każdego komponentu i używam samodzielnego magazynu klucz-wartość. Głównym celem jest uruchomienie środowiska APIC v12, abyś mógł eksplorować i demonstrować v12.

Dodatkowo przewodnik pozwala na wdrożenie każdego pojedynczego podsystemu. Możesz wdrożyć wszystkie z nich, ale nie ma między nimi zależności, więc możesz wybrać komponenty potrzebne dla Twojego konkretnego przypadku użycia.

1. Utwórz przestrzeń nazw z odpowiednim kluczem uprawniającym.
    Jeśli nie masz jeszcze dostępnego klucza, możesz go uzyskać z [Biblioteki oprogramowania kontenerowego](https://myibm.ibm.com/products-services/containerlibrary).
    
    ```
    scripts/02a-cp4i-ns-key-config.sh -n tools -k <YOUR_ENTITLEMENT_KEY>
    ```
2. Zainstaluj operator DataPower.
    
    ```
    scripts/00d-cp4i-operators-install.sh -o datapower
    ```
   Potwierdź, że operator został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
   ```
   scripts/00e-cp4i-ckeck-operator-deploy.sh -o datapower
   ```
   Powinieneś otrzymać odpowiedź taką jak ta:
   
   ```
   Check CP4I Operators deployment.
   INFO: Operator Short Name is set to datapower
   INFO: Base Namespace is set to openshift-operators
   Succeeded
   ```
3. Wdróż źródło katalogu APIC.
   
    ```
    oc apply -f ./catalog-sources/CD/07-api-connect-v12-catalog-source.yaml
    ```
    Potwierdź, że źródło katalogu zostało pomyślnie wdrożone przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    echo -n -e "\033[1;33m";oc get catalogsources ibm-apiconnect-catalog -n openshift-marketplace -o jsonpath='{.status.connectionState.lastObservedState}';echo -e "\033[0m"
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    READY
    ```
4. Wdróż operator APIC.
   
    ```
    oc apply -f ./subscriptions/CD/04-api-connect-v12-subscription.yaml
    ```
    Potwierdź, że operator został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00e-cp4i-ckeck-operator-deploy.sh -o apiconnect
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Operators deployment.
    INFO: Operator Short Name is set to datapower
    INFO: Base Namespace is set to openshift-operators
    Succeeded
    ```
5. Zainstaluj operator Cert Manager:
   
   ```
   scripts/00f-cert-manager-operator-install.sh
   ```
   Potwierdź, że subskrypcja została pomyślnie zakończona przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
   ```
   scripts/00e-cp4i-ckeck-operator-deploy.sh -o cert-manager -n cert-manager-operator
   ```
   Powinieneś otrzymać odpowiedź taką jak ta:
   
   ```
   Check CP4I Operators deployment.
   INFO: Operator Short Name is set to cert-manager
   INFO: Base Namespace is set to cert-manager-operator
   Succeeded
   ```
6. Zainstaluj operator Common Services:
   
   ```
   scripts/00d-cp4i-operators-install.sh -o common-services
   ```
   Potwierdź, że operator został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
   ```
   scripts/00e-cp4i-ckeck-operator-deploy.sh -o common-services
   ```
   Powinieneś otrzymać odpowiedź taką jak ta:
   
   ```
   Check CP4I Operators deployment.
   INFO: Operator Short Name is set to common-services
   INFO: Base Namespace is set to openshift-operators
   Succeeded
   ```
7. Wdróż Mail Server:
   
    ```
    scripts/30a-mailpit-deploy-mail-server.sh
    ```
    Zanotuj informacje podane na końcu skryptu, aby uzyskać dostęp do Mail Server później.
8. Wdróż podsystem API Manager:
   
    ```
    scripts/87a-apic-management-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c managementcluster -i management
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to managementcluster
    Running
    ```
    Wykonaj konfigurację początkową:
   
    ```
    scripts/87j-apic-initial-config.sh
    ```
    Utwórz organizację dostawcy (UWAGA - Zastąp wartości własnymi przed uruchomieniem skryptu):
   
    ```
    scripts/87k-apic-new-porg-lur.sh -u "<user-id>,<user-email>,<user-fname>,<user-lname>"
    ```
9. Wdróż podsystem Analytics (opcjonalnie):
   
    ```
    scripts/87g-apic-analytics-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c analyticscluster -i analytics
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to analyticscluster
    Running
    ```
    Dodaj usługę Analytics do topologii:
   
    ```
    scripts/87l-apic-analytics-config.sh
    ```
10. Wdróż podsystem DP API Gateway (opcjonalnie):
   
    ```
    scripts/87b-apic-dp-api-gw-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c gatewaycluster -i gwv6
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to gatewaycluster
    Running
    ```
    Dodaj usługę DP API Gateway do topologii:
   
    ```
    scripts/87m-apic-dp-api-gateway-config.sh
    ```
11. Wdróż podsystem DP Gateway v5 (opcjonalnie):
   
    ```
    scripts/87c-apic-dp-v5-gw-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c gatewaycluster -i gwv5
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to gatewaycluster
    Running
    ```
    Dodaj usługę DP v5 Gateway do topologii:
   
    ```
    scripts/87n-apic-dp-v5-gateway-config.sh
    ```
12. Wdróż podsystem wM API Gateway (opcjonalnie):
   
    ```
    scripts/87d-apic-wm-gw-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
   
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c wmapigatewaycluster -i wmapigateway
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
   
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to wmapigatewaycluster
    Running
    ```
    Dodaj usługę wM API Gateway do topologii:
    
    ```
    scripts/87o-apic-wm-api-gateway-config.sh
    ```
13. Wdróż podsystem DP Nano Gateway (opcjonalnie):
    Skonfiguruj certyfikaty dla Key-Value Store:
    
    ```
    scripts/87z-apic-setup-valkey-certs.sh tools valkey-tls
    ```
    Wdróż instancję Key-Value Store:
    
    ```
    scripts/87y-apic-valkey-deploy.sh
    ```
    Potwierdź, że instancja została pomyślnie wdrożona przed przejściem do następnego kroku, uruchamiając następujące polecenie:
    
    ```
    echo -n -e "\033[1;33m";oc get pods valkey-0 --no-headers -n tools;echo -n -e "\033[0m"
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
    
    ```
    valkey-0   1/1   Running   0     34m
    ```
    Wdróż operator DP Nano Gateway:
    
    ```
    scripts/87x-apic-nano-gw-operator-deploy.sh
    ```
    Wdróż podsystem DP Nano Gateway:
    
    ```
    scripts/87e-apic-nano-gw-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
    
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c nanogatewaycluster -i ngw
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
    
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to nanogatewaycluster
    Running
    ```
    Dodaj usługę DP Nano Gateway do topologii:
    
    ```
    scripts/87p-apic-dp-nano-gateway-config.sh
    ```
14. Wdróż podsystem CMS Developer Portal (opcjonalnie):
    
    ```
    scripts/87f-apic-cms-dev-portal-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
    
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c portalcluster -i portal
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
    
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to portalcluster
    Running
    ```
    Dodaj usługę CMS Developer Portal do topologii:
    
    ```
    scripts/87q-apic-cms-dev-portal-config.sh
    ```
15. Wdróż podsystem wM Developer Portal (opcjonalnie):
    
    ```
    scripts/87i-apic-wm-dev-portal-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
    
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c devportalcluster -i wm-devportal
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
    
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to devportalcluster
    Running
    ```
    Dodaj usługę wM Developer Portal do topologii:
    
    ```
    scripts/87r-apic-wm-dev-portal-config.sh
    ```
16. Wdróż podsystem Federated API Management (opcjonalnie):
    
    ```
    scripts/87h-apic-fed-mgmt-inst-deploy.sh
    ```
    Potwierdź, że podsystem został pomyślnie wdrożony przed przejściem do następnego kroku, uruchamiając następujące polecenie:
    
    ```
    scripts/00g-cp4i-ckeck-instance-deploy.sh -c federatedapimanagementcluster -i fam
    ```
    Powinieneś otrzymać odpowiedź taką jak ta:
    
    ```
    Check CP4I Capability instance deployment.
    INFO: Base Namespace is set to tools
    INFO: Resource Type is set to federatedapimanagementcluster
    Running
    ```
    Skonfiguruj Federated API Management w API Manager:
    
    ```
    scripts/87s-apic-fam-config.sh
    ```
17. Dodatkowa konfiguracja dla katalogu Sandbox w organizacji dostawcy:
    Dodaj DP API Gateway, wM API Gateway i DP Nano Gateway:
    
    ```
    scripts/87t-apic-porg-config-gtwys.sh
    ```
    Dodaj wM Dev Portal (opcjonalnie):
    
    ```
    scripts/87u-apic-porg-config-ptl.sh
    ```

Jeśli dotarłeś do tego punktu, wszystkie podsystemy powinny być uruchomione i skonfigurowane w API Manager z podstawową konfiguracją, aby mieć funkcjonalne środowisko. Pewna ręczna konfiguracja jest nadal wymagana dla wM Developer Portal i Federated API Management w przypadku, gdy planujesz demonstrować te komponenty. Twój stos APIC v12 powinien wyglądać jak ten poniżej:

![Topologia APICv12](images/APIC_v12_Topology.png)

Należy zauważyć, że przy pierwszym logowaniu do CMC będziesz musiał zmienić hasło `admin`.

Możesz użyć następującego skryptu, aby zebrać wszystkie punkty końcowe w swoim stosie i możesz dodać nowe hasło `admin`, którego planujesz użyć podczas pierwszego logowania jako parametr, aby mieć wszystkie informacje razem.
```
scripts/87w-apic-config-info.sh -k "<new-admin-password>"
```

Udanych demonstracji!