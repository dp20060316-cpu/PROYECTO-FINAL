package edu.uta.comunicacion;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication(scanBasePackages = "edu.uta")
public class AnnouncementServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(AnnouncementServiceApplication.class, args);
    }
}
