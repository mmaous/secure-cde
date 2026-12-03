  # Stage 1: Build
  FROM eclipse-temurin:21-jdk-alpine@sha256:c07bb82e004a166b5d3d63b84ad70e2e822f228505e2e0c0b8dfdc2890d22f13 AS builder

  WORKDIR /app
  COPY mvnw .
  COPY .mvn .mvn
COPY pom.xml .
COPY src src
# Ensure maven wrapper is executable
RUN chmod +x ./mvnw
RUN ./mvnw clean package -DskipTests

  # Stage 2: Runtime
  FROM eclipse-temurin:21-jre-alpine@sha256:5d7689f47d670aca766b9503a70bccc2d73b4eb9221ae8f714ae958313c4ce70
  WORKDIR /app

  RUN apk upgrade --no-cache

# Create a non-root user and group (Required for PSS Restricted)
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser:appgroup

COPY --from=builder /app/target/*.jar app.jar

# Enforce strict memory limits for 4GB Kubernetes nodes
ENTRYPOINT ["java", "-Xms128m", "-Xmx256m", "-jar", "/app/app.jar"]
