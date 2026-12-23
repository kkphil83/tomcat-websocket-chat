FROM image-registry.openshift-image-registry.svc:5000/app/jws70-openjdk17-openshift-rhel9:7.0.3-4

# JWS_HOME=/opt/jws-7.0/tomcat (base image ENV)
# gid 0 + g=u: OpenShift runs containers with an arbitrary UID in the root group
# pom.xml finalName = ${project.artifactId} -> target/websocket-chat.war
COPY --from=builder --chown=185:0 --chmod=664 /build/target/websocket-chat.war /opt/jws-7.0/tomcat/webapps/myapp.war

# To serve at context root "/", use ROOT.war instead:
# COPY --from=builder --chown=185:0 --chmod=664 /build/target/websocket-chat.war /opt/jws-7.0/tomcat/webapps/ROOT.war

USER 185

EXPOSE 8080
