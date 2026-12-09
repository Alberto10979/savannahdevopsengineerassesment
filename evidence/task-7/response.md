The incidence response procedure that I use is identifying the failure and the extent of its impact.Hompepage can stay up  while /ready returns 502meaning the page can load  even if it does not fetch data
Identifying the failing component, in prometheus up=1 the machine can be reached but probe_success=0 the app on the machine cannot be reached.
use docker ps-a to check all containers running and stopped. and sudo docker logs --tail=100 to check the last 100 logs.
The 502 is as a result of a stopped app/container. If its running but not ready, most probable reason is that it is not connected to the database, or connection to the database failed.(503).Check the health of the Postgreql and whether it can be queried by the application
Service restoration based on the findings. /ready returns 200, probe_success =1 and the webhooks logs are resolved. Record the when the alert was fired, what was found and the thing that restored the service.
