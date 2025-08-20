mount:
	nohup minikube mount "D:/vnpt/New folder/source_data:/mnt/source_data" >/dev/null 2>&1 &
	nohup minikube mount "D:/vnpt/New folder/notebooks:/mnt/notebooks" >/dev/null 2>&1 &
	nohup minikube mount "D:/vnpt/New folder/config:/mnt/config" >/dev/null 2>&1 &
.PHONY: mount
